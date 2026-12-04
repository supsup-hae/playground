package dev.supsuphae.recipe_slot_manager

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbDeviceConnection
import android.hardware.usb.UsbEndpoint
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Dart `AndroidPtpTransport` 와 USB bulk 바이트를 주고받는다.
 * 세션 열기와 컨테이너 조립·해석은 Dart 가 맡고, 여기서는 장치를 열고 바이트를 그대로 옮긴다.
 * USB 작업은 모두 한 작업 스레드에서 차례로 하고, 결과는 메인 스레드에서 돌려준다.
 */
class PtpChannel(private val context: Context) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL = "recipe_slot_manager/ptp"
        private const val FUJIFILM_VENDOR_ID = 0x04CB
        private const val TRANSFER_TIMEOUT_MS = 5000
        private const val CONTROL_TIMEOUT_MS = 1000

        /** Logcat tag for each USB step: `adb logcat -s RSM-USB`. */
        private const val TAG = "RSM-USB"

        /** PTP response code OK, as Get Device Status reports it. */
        private const val PTP_OK = 0x2001

        /** PTP response code Device Busy: the camera is still recovering. */
        private const val PTP_BUSY = 0x2019

        /** How long the USB permission dialog may stay unanswered. */
        private const val PERMISSION_TIMEOUT_MS = 60_000L

        /** How long recovery waits for the camera to stop being busy. */
        private const val SETTLE_MS = 3000L

        /** Short reads that empty what an earlier host left in the IN pipe, for at most [DRAIN_MS]. */
        private const val DRAIN_READ_MS = 100
        private const val DRAIN_MS = 3000L

        /** A failed read that ends this much before its timeout was refused, not timed out. */
        private const val EARLY_FAILURE_MARGIN_MS = 200

        /**
         * Most bytes one bulk transfer asks for. The kernel allocates a buffer
         * of the asked size in one piece for every transfer, and a phone
         * often cannot find 1 MiB: the read then fails at once (-1) while the
         * pipe is fine and the camera, holding its reply, reports busy
         * (2026-11-29, Galaxy S26 Ultra). 16 KiB is the size Android always
         * allowed; longer data comes in several reads, which Dart joins.
         */
        private const val CHUNK_SIZE = 16 * 1024
        private const val ACTION_USB_PERMISSION =
            "dev.supsuphae.recipe_slot_manager.USB_PERMISSION"
    }

    /** 채널로 돌려줄 오류. [code] 는 Swift `PtpChannel` 과 같은 이름을 쓴다. */
    private class PtpError(val code: String, message: String) : Exception(message)

    private class Link(
        val device: UsbDevice,
        val connection: UsbDeviceConnection,
        val usbInterface: UsbInterface,
        val bulkIn: UsbEndpoint,
        val bulkOut: UsbEndpoint,
    )

    private val usb = context.getSystemService(Context.USB_SERVICE) as UsbManager
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    /** 작업 스레드에서만 읽고 쓴다. */
    private var link: Link? = null

    /** 연결된 카메라가 빠졌을 때 메인 스레드에서 부른다. [MainActivity] 가 Dart 에 `detached` 를 보낸다. */
    var onDetached: (() -> Unit)? = null

    /** 지금 연결한 카메라가 빠지면 연결을 정리하고 [onDetached] 를 부른다. 다음 명령은 disconnected 로 끝난다. */
    private val detachReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val detached = detachedDevice(intent) ?: return
            Log.i(TAG, "detached: %04X:%04X".format(detached.vendorId, detached.productId))
            worker.execute {
                if (detached.deviceName == link?.device?.deviceName) {
                    close()
                    main.post { onDetached?.invoke() }
                }
            }
        }
    }

    /** Called on the main thread when a Fujifilm camera is plugged in. [MainActivity] sends `attached` to Dart. */
    var onAttached: (() -> Unit)? = null

    private val attachReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val attached = detachedDevice(intent) ?: return
            Log.i(TAG, "attached: %04X:%04X".format(attached.vendorId, attached.productId))
            if (attached.vendorId == FUJIFILM_VENDOR_ID) onAttached?.invoke()
        }
    }

    init {
        register(detachReceiver, IntentFilter(UsbManager.ACTION_USB_DEVICE_DETACHED))
        register(attachReceiver, IntentFilter(UsbManager.ACTION_USB_DEVICE_ATTACHED))
    }

    /** 액티비티가 끝날 때 부른다. 리시버를 풀고, 연결을 닫고, 작업 스레드를 끝낸다. */
    fun dispose() {
        context.unregisterReceiver(detachReceiver)
        context.unregisterReceiver(attachReceiver)
        worker.execute { close() }
        worker.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "open" -> open(result)
            "watch" -> {
                // A camera already plugged in at launch counts as attached.
                if (usb.deviceList.values.any { it.vendorId == FUJIFILM_VENDOR_ID }) {
                    main.post { onAttached?.invoke() }
                }
                result.success(null)
            }
            "write" -> {
                val bytes = call.arguments as? ByteArray
                    ?: return result.error("arguments", "전송할 데이터가 없습니다", null)
                runOnWorker(result) { write(bytes); null }
            }
            "read" -> {
                val timeoutMs = (call.arguments as? Number)?.toInt() ?: TRANSFER_TIMEOUT_MS
                runOnWorker(result) { read(timeoutMs) }
            }
            "close" -> runOnWorker(result) { close(); null }
            "reset" -> runOnWorker(result) { reset(); null }
            else -> result.notImplemented()
        }
    }

    // ---------- open ----------

    private fun open(result: MethodChannel.Result) {
        Log.i(TAG, "open: ${usbSummary()}")
        val device = usb.deviceList.values.firstOrNull {
            it.vendorId == FUJIFILM_VENDOR_ID && stillImageInterface(it) != null
        }
        if (device == null) {
            result.error(
                "connect",
                "후지필름 카메라를 찾지 못했습니다(${usbSummary()}). " +
                    "USB 케이블과 카메라의 PC 연결 모드를 확인하세요",
                null,
            )
            return
        }
        if (usb.hasPermission(device)) {
            runOnWorker(result) { connect(device) }
            return
        }
        requestPermission(device) { granted ->
            if (granted) {
                runOnWorker(result) { connect(device) }
            } else {
                result.error("permission", "USB 사용 권한이 허용되지 않았습니다. 카메라를 다시 연결해 권한을 허용하세요", null)
            }
        }
    }

    /**
     * Asks for USB access and answers [onResult] once: with the user's choice,
     * or with false after [PERMISSION_TIMEOUT_MS] when no answer comes (the
     * dialog went away without one), so the connection never waits forever.
     */
    private fun requestPermission(device: UsbDevice, onResult: (Boolean) -> Unit) {
        var answered = false
        lateinit var receiver: BroadcastReceiver
        fun answer(granted: Boolean) {
            if (answered) return
            answered = true
            runCatching { context.unregisterReceiver(receiver) }
            onResult(granted)
        }
        receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                answer(intent.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false))
            }
        }
        register(receiver, IntentFilter(ACTION_USB_PERMISSION))
        main.postDelayed({ answer(false) }, PERMISSION_TIMEOUT_MS)
        // 시스템이 결과를 extra 로 넣으므로 mutable 이어야 하고, 그래서 명시적 intent 여야 한다.
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_MUTABLE
        } else {
            0
        }
        val intent = Intent(ACTION_USB_PERMISSION).setPackage(context.packageName)
        usb.requestPermission(device, PendingIntent.getBroadcast(context, 0, intent, flags))
    }

    /** 작업 스레드에서 장치를 열고 PTP 인터페이스를 잡는다. 이미 열려 있으면 닫고 다시 연다. */
    private fun connect(device: UsbDevice): Map<String, String> {
        close()
        val usbInterface = stillImageInterface(device)
            ?: throw PtpError("connect", "카메라에 PTP 인터페이스가 없습니다. 카메라의 PC 연결 모드를 확인하세요")
        val bulkIn = bulkEndpoint(usbInterface, UsbConstants.USB_DIR_IN)
        val bulkOut = bulkEndpoint(usbInterface, UsbConstants.USB_DIR_OUT)
        if (bulkIn == null || bulkOut == null) {
            throw PtpError("connect", "카메라에 USB 데이터 전송 엔드포인트(bulk)가 없습니다")
        }
        val connection = usb.openDevice(device)
            ?: throw PtpError("connect", "USB 장치를 열지 못했습니다")
        // force: 기본 MTP 처리가 잡은 커널 드라이버를 떼어 낸다.
        if (!connection.claimInterface(usbInterface, true)) {
            connection.close()
            throw PtpError("connect", "다른 앱이 카메라를 사용 중입니다. 사진 가져오기 알림을 닫고 다시 연결하세요")
        }
        val opened = Link(device, connection, usbInterface, bulkIn, bulkOut)
        // Kept at once, so close() releases the claim even if a step below fails.
        link = opened
        Log.i(
            TAG,
            "connect: ${device.productName} interface ${usbInterface.id}" +
                " alt ${usbInterface.alternateSetting}" +
                " in 0x%02X/%d out 0x%02X/%d status %s".format(
                    bulkIn.address, bulkIn.maxPacketSize,
                    bulkOut.address, bulkOut.maxPacketSize,
                    statusText(deviceStatus(opened)),
                ),
        )
        prepare(opened)
        return mapOf("name" to (device.productName ?: "Fujifilm"))
    }

    /**
     * Leaves the camera ready for a new session. Another host (the system's
     * photo import, an earlier run of this app) may have stopped mid-command:
     * a camera that reports an error is recovered, and data still waiting in
     * the IN pipe is read and dropped so it is not taken for our reply.
     */
    private fun prepare(current: Link) {
        val status = deviceStatus(current)
        if (status != null && status != PTP_OK) recover(current, "prepare")
        drain(current, "prepare")
    }

    /**
     * Reads and drops what the camera still sends for an earlier host's
     * command, until a read comes back empty or [DRAIN_MS] has passed. A
     * camera busy sending to a host that is gone stays busy until it is read.
     */
    private fun drain(current: Link, step: String): Int {
        var drained = 0
        val buffer = ByteArray(CHUNK_SIZE)
        val until = SystemClock.elapsedRealtime() + DRAIN_MS
        while (SystemClock.elapsedRealtime() < until) {
            val started = SystemClock.elapsedRealtime()
            val n = current.connection.bulkTransfer(
                current.bulkIn, buffer, buffer.size, DRAIN_READ_MS,
            )
            if (n < 0 && SystemClock.elapsedRealtime() - started < DRAIN_READ_MS / 2) {
                // Refused at once rather than empty: a camera that stalls an
                // idle read must not be left halted for our first command.
                Log.i(TAG, "$step: idle read refused, in ${clearIfHalted(current, current.bulkIn)}")
            }
            if (n <= 0) break
            drained += n
        }
        if (drained > 0) Log.i(TAG, "$step: dropped $drained bytes left in the IN pipe")
        return drained
    }

    /**
     * Still image class Cancel Request (0x64): ends the command the camera is
     * busy with. The other host's transaction ID is not known, so all ones.
     */
    private fun cancelRequest(current: Link): Int {
        val data = byteArrayOf(0x01, 0x40, -1, -1, -1, -1) // 0x4001, ID 0xFFFFFFFF
        return current.connection.controlTransfer(
            0x21, 0x64, 0, current.usbInterface.id, data, data.size, CONTROL_TIMEOUT_MS,
        )
    }

    /** Get Device Status until the camera is not busy, at most [SETTLE_MS]. */
    private fun settledStatus(current: Link): Int? {
        val until = SystemClock.elapsedRealtime() + SETTLE_MS
        var status = deviceStatus(current)
        while (status == PTP_BUSY && SystemClock.elapsedRealtime() < until) {
            SystemClock.sleep(50)
            status = deviceStatus(current)
        }
        return status
    }

    /** USB devices the phone sees, for the "not found" message: `04CB:02FC 클래스 6`. */
    private fun usbSummary(): String {
        val devices = usb.deviceList.values
        if (devices.isEmpty()) return "연결된 USB 없음"
        return "연결된 USB: " + devices.joinToString(", ") { d ->
            val classes = (0 until d.interfaceCount).map { d.getInterface(it).interfaceClass }
            "%04X:%04X 클래스 %s".format(d.vendorId, d.productId, classes.joinToString("·"))
        }
    }

    /** Standard CLEAR_FEATURE(ENDPOINT_HALT) on [endpoint]. */
    private fun clearHalt(current: Link, endpoint: UsbEndpoint): Int =
        current.connection.controlTransfer(
            0x02, 0x01, 0, endpoint.address, null, 0, CONTROL_TIMEOUT_MS,
        )

    /**
     * Recovery after a refused transfer, in the still image class order: read
     * the status, clear both pipes, and only if the camera is still not OK send
     * Device Reset (0x66), which drops its session and half-done transaction.
     */
    private fun reset() = recover(requireLink(), "reset")

    /**
     * In the still image class order: wait while busy; if still busy, read
     * out what the camera is sending and cancel that command, then wait for
     * the cancel to finish; reset only a camera that reports trouble; and
     * clear halted pipes last, because a camera halts them again while it
     * finishes a cancel or reset.
     */
    private fun recover(current: Link, step: String) {
        val before = settledStatus(current)
        var steps = "status ${statusText(before)}"
        var status = before
        if (before == PTP_BUSY) {
            // Busy with a command for someone else (the system's photo
            // import, an earlier run).
            val dropped = drain(current, step)
            val cancel = cancelRequest(current)
            status = settledStatus(current)
            steps += " -> dropped $dropped bytes, cancel $cancel -> status ${statusText(status)}"
        }
        // With no status (Get Device Status unanswered) a reset could drop a
        // working link, so only a reported problem is reset.
        if (status != null && status != PTP_OK) {
            val reset = current.connection.controlTransfer(
                0x21, 0x66, 0, current.usbInterface.id, null, 0, CONTROL_TIMEOUT_MS,
            )
            status = settledStatus(current)
            steps += " -> device reset $reset -> status ${statusText(status)}"
        }
        steps += " -> in ${clearIfHalted(current, current.bulkIn)}" +
            ", out ${clearIfHalted(current, current.bulkOut)}"
        Log.i(TAG, "$step: $steps")
    }

    /**
     * Standard GET_STATUS on [endpoint]: true when it is halted, null when the
     * camera does not answer.
     */
    private fun endpointHalted(current: Link, endpoint: UsbEndpoint): Boolean? {
        val buffer = ByteArray(2)
        val read = current.connection.controlTransfer(
            0x82, 0x00, 0, endpoint.address, buffer, buffer.size, CONTROL_TIMEOUT_MS,
        )
        if (read < 2) return null
        return (buffer[0].toInt() and 1) != 0
    }

    /**
     * Clears [endpoint] only when it is halted (or its state is unknown):
     * clearing a running pipe resets its data toggle, which some cameras do
     * not follow. Returns what it found and did, for the log.
     */
    private fun clearIfHalted(current: Link, endpoint: UsbEndpoint): String =
        when (endpointHalted(current, endpoint)) {
            false -> "running"
            true -> "halted, cleared ${clearHalt(current, endpoint)}"
            null -> "unknown, cleared ${clearHalt(current, endpoint)}"
        }

    private fun statusText(status: Int?): String =
        status?.let { "0x%04X".format(it) } ?: "none"

    /** Still image class Get Device Status (0x67): the PTP response code, if any. */
    private fun deviceStatus(current: Link): Int? {
        val buffer = ByteArray(32)
        val read = current.connection.controlTransfer(
            0xA1, 0x67, 0, current.usbInterface.id, buffer, buffer.size, CONTROL_TIMEOUT_MS,
        )
        if (read < 4) return null
        return (buffer[2].toInt() and 0xFF) or ((buffer[3].toInt() and 0xFF) shl 8)
    }

    private fun stillImageInterface(device: UsbDevice): UsbInterface? =
        (0 until device.interfaceCount)
            .map { device.getInterface(it) }
            .firstOrNull { it.interfaceClass == UsbConstants.USB_CLASS_STILL_IMAGE }

    private fun bulkEndpoint(usbInterface: UsbInterface, direction: Int): UsbEndpoint? =
        (0 until usbInterface.endpointCount)
            .map { usbInterface.getEndpoint(it) }
            .firstOrNull {
                it.type == UsbConstants.USB_ENDPOINT_XFER_BULK && it.direction == direction
            }

    // ---------- write / read / close ----------

    private fun write(bytes: ByteArray) {
        val current = requireLink()
        var offset = 0
        while (offset < bytes.size) {
            val sent = current.connection.bulkTransfer(
                current.bulkOut, bytes, offset, minOf(bytes.size - offset, CHUNK_SIZE),
                TRANSFER_TIMEOUT_MS,
            )
            // 0 이면 offset 이 늘지 않아 같은 바이트를 끝없이 보내게 된다.
            if (sent <= 0) {
                if (unplugged(current)) {
                    throw PtpError("disconnected", "카메라 연결이 끊겼습니다")
                }
                val status = statusText(deviceStatus(current))
                val out = clearIfHalted(current, current.bulkOut)
                Log.w(TAG, "write ${bytes.size}B at $offset: result $sent, status $status, out $out")
                throw PtpError("timeout", "USB 쓰기 실패 (결과 $sent, 상태 $status, 엔드포인트 $out)")
            }
            offset += sent
        }
        // 길이가 패킷 크기의 배수면 0바이트 패킷으로 전송 끝을 알린다.
        if (bytes.size % current.bulkOut.maxPacketSize == 0) {
            current.connection.bulkTransfer(current.bulkOut, ByteArray(0), 0, TRANSFER_TIMEOUT_MS)
        }
    }

    private fun read(timeoutMs: Int): ByteArray {
        val current = requireLink()
        val buffer = ByteArray(CHUNK_SIZE)
        val started = SystemClock.elapsedRealtime()
        val received = current.connection.bulkTransfer(
            current.bulkIn, buffer, buffer.size, timeoutMs,
        )
        if (received < 0) {
            if (unplugged(current)) {
                throw PtpError("disconnected", "카메라 연결이 끊겼습니다")
            }
            val elapsed = SystemClock.elapsedRealtime() - started
            if (elapsed >= timeoutMs - EARLY_FAILURE_MARGIN_MS) {
                Log.w(TAG, "read: timed out after ${elapsed}ms")
                throw PtpError("timeout", "USB 응답 시간 초과 (${elapsed}ms)")
            }
            // Ended at once: the camera stalled the pipe. Its status says why.
            val status = statusText(deviceStatus(current))
            val pipe = clearIfHalted(current, current.bulkIn)
            Log.w(TAG, "read: result $received after ${elapsed}ms, status $status, in $pipe")
            throw PtpError(
                "stall",
                "카메라가 응답을 거부했습니다 (${elapsed}ms, 상태 $status)",
            )
        }
        return buffer.copyOf(received)
    }

    private fun close() {
        val current = link ?: return
        link = null
        current.connection.releaseInterface(current.usbInterface)
        current.connection.close()
    }

    private fun requireLink(): Link =
        link ?: throw PtpError("disconnected", "카메라가 연결되지 않았습니다")

    // ---------- 도우미 ----------

    /**
     * Runs [task] on the worker and answers [result] exactly once. Any other
     * exception (a revoked permission, a closed connection) is answered too:
     * a call left unanswered would keep the app waiting on the camera forever.
     */
    private fun runOnWorker(result: MethodChannel.Result, task: () -> Any?) {
        worker.execute {
            try {
                val value = task()
                main.post { result.success(value) }
            } catch (e: PtpError) {
                main.post { result.error(e.code, e.message, null) }
            } catch (e: Exception) {
                Log.e(TAG, "unexpected", e)
                main.post { result.error("usb", "USB 오류: ${e.message ?: e.javaClass.simpleName}", null) }
            }
        }
    }

    /** The linked camera is no longer on USB (pulled out mid-transfer). */
    private fun unplugged(current: Link): Boolean =
        usb.deviceList.values.none { it.deviceName == current.device.deviceName }

    private fun detachedDevice(intent: Intent): UsbDevice? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(UsbManager.EXTRA_DEVICE, UsbDevice::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(UsbManager.EXTRA_DEVICE)
        }

    private fun register(receiver: BroadcastReceiver, filter: IntentFilter) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            context.registerReceiver(receiver, filter)
        }
    }
}
