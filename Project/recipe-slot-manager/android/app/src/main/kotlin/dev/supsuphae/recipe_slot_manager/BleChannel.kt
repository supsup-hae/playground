package dev.supsuphae.recipe_slot_manager

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

/**
 * Moves Bluetooth LE bytes for Dart `lib/ble/` (phase 7a): scanning for
 * Fujifilm cameras, the link, OS bonding, and single GATT reads, writes and
 * subscriptions. The camera protocol (registration, the settings-backup
 * transfer) lives in Dart, as the PTP protocol does for USB.
 *
 * Android runs one GATT operation at a time; Dart sends them one by one and
 * a second one while another is pending fails with `busy`. Values the camera
 * pushes go to Dart as `value` calls, a dropped link as `disconnected`.
 *
 * Errors: `denied` (no permission), `disabled` (Bluetooth off),
 * `unsupported` (no Bluetooth LE), `notConnected`, `busy`, `timeout`,
 * `missing` (no such characteristic), `gatt` (the camera refused; details
 * carry the ATT status).
 */
@SuppressLint("MissingPermission")
class BleChannel(
    private val activity: Activity,
    private val methods: MethodChannel,
) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL = "recipe_slot_manager/ble"
        private const val REQUEST_CODE = 4032
        private const val ENABLE_CODE = 4033
        private const val TAG = "RSM-BLE"

        /** Bluetooth SIG company id in Fujifilm's manufacturer data. */
        private const val FUJIFILM_COMPANY_ID = 0x04D8
        private const val MTU = 517
        private const val OP_TIMEOUT_MS = 15_000L
        private const val DISCOVERY_ATTEMPTS = 3
        private val CCCD: UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")
    }

    private val main = Handler(Looper.getMainLooper())
    private val adapter: BluetoothAdapter? =
        (activity.getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager?)?.adapter

    private var pendingAccess: MethodChannel.Result? = null
    private var pendingEnable: MethodChannel.Result? = null
    private var gatt: BluetoothGatt? = null

    /** The one GATT operation waiting for its callback. */
    private var pending: Pending? = null

    private class Pending(val name: String, val result: MethodChannel.Result, val timeout: Runnable)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestAccess" -> requestAccess(result)
            "state" -> result.success(state())
            "requestEnable" -> requestEnable(result)
            "openSettings" -> openSettings(result)
            "scan" -> scan(call.argument<Int>("timeoutMs") ?: 6000, result)
            "bonded" -> result.success(device(call)?.bondState == BluetoothDevice.BOND_BONDED)
            "bond" -> bond(call, result)
            "connect" -> connect(call, result)
            "read" -> read(call, result)
            "write" -> write(call, result)
            "subscribe" -> subscribe(call, result)
            "disconnect" -> {
                close()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    // ---- permission and state ----

    private fun permissions(): Array<String> =
        if (Build.VERSION.SDK_INT >= 31) {
            arrayOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
        } else {
            // Android 11 and lower find BLE devices only with location access.
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }

    private fun granted() = permissions().all {
        activity.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
    }

    private fun requestAccess(result: MethodChannel.Result) {
        if (granted()) return result.success(true)
        if (pendingAccess != null) return result.error("busy", "권한 요청이 진행 중입니다", null)
        pendingAccess = result
        activity.requestPermissions(permissions(), REQUEST_CODE)
    }

    /** [MainActivity.onRequestPermissionsResult] hands it over; true if it was this channel's. */
    fun onPermissionResult(requestCode: Int): Boolean {
        if (requestCode != REQUEST_CODE) return false
        pendingAccess?.success(granted())
        pendingAccess = null
        return true
    }

    /** Asks Android to turn Bluetooth on (its own dialog); true once it is on. */
    @Suppress("DEPRECATION")
    private fun requestEnable(result: MethodChannel.Result) {
        when (state()) {
            "unsupported" -> return result.error("unsupported", "이 휴대폰은 블루투스 LE 를 쓸 수 없습니다", null)
            "on" -> return result.success(true)
        }
        if (Build.VERSION.SDK_INT >= 31 && !granted()) {
            return result.error("denied", "블루투스 권한이 없습니다", null)
        }
        if (pendingEnable != null) return result.error("busy", "블루투스 켜기 요청이 진행 중입니다", null)
        pendingEnable = result
        try {
            activity.startActivityForResult(Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE), ENABLE_CODE)
        } catch (e: Exception) {
            pendingEnable = null
            result.error("disabled", "블루투스를 켜는 창을 열지 못했습니다", null)
        }
    }

    /** [MainActivity.onActivityResult] hands it over; true if it was this channel's. */
    fun onActivityResult(requestCode: Int): Boolean {
        if (requestCode != ENABLE_CODE) return false
        pendingEnable?.success(state() == "on")
        pendingEnable = null
        return true
    }

    /** Opens this app's page in Android settings, where a refused permission can be allowed. */
    private fun openSettings(result: MethodChannel.Result) {
        val intent = Intent(
            android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            android.net.Uri.fromParts("package", activity.packageName, null),
        )
        try {
            activity.startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.success(false)
        }
    }

    private fun state(): String = when {
        adapter == null || !activity.packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE) -> "unsupported"
        !adapter.isEnabled -> "off"
        else -> "on"
    }

    /** Fails [result] and returns false when Bluetooth cannot be used now. */
    private fun ready(result: MethodChannel.Result): Boolean {
        when (state()) {
            "unsupported" -> result.error("unsupported", "이 휴대폰은 블루투스 LE 를 쓸 수 없습니다", null)
            "off" -> result.error("disabled", "블루투스가 꺼져 있습니다", null)
            else -> {
                if (granted()) return true
                result.error("denied", "블루투스 권한이 없습니다", null)
            }
        }
        return false
    }

    private fun device(call: MethodCall): BluetoothDevice? =
        call.argument<String>("address")?.let { runCatching { adapter?.getRemoteDevice(it) }.getOrNull() }

    // ---- scanning ----

    /**
     * Lists the Fujifilm cameras heard within [timeoutMs]: `{address, name,
     * data (manufacturer data after the company id), services, bonded}`. The
     * scan is unfiltered at the OS level (an empty manufacturer filter is
     * unreliable on some phones) and filtered here.
     */
    private fun scan(timeoutMs: Int, result: MethodChannel.Result) {
        if (!ready(result)) return
        val scanner = adapter!!.bluetoothLeScanner
            ?: return result.error("disabled", "블루투스가 꺼져 있습니다", null)
        val found = LinkedHashMap<String, Map<String, Any?>>()
        var done = false
        val callback = object : ScanCallback() {
            override fun onScanResult(callbackType: Int, r: ScanResult) {
                val record = r.scanRecord ?: return
                val data = record.getManufacturerSpecificData(FUJIFILM_COMPANY_ID) ?: return
                found[r.device.address] = mapOf(
                    "address" to r.device.address,
                    "name" to (record.deviceName ?: runCatching { r.device.name }.getOrNull()),
                    "data" to data,
                    "services" to (record.serviceUuids?.map { it.uuid.toString() } ?: emptyList<String>()),
                    "bonded" to (r.device.bondState == BluetoothDevice.BOND_BONDED),
                )
            }

            override fun onScanFailed(errorCode: Int) {
                if (done) return
                done = true
                main.post { result.error("scanFailed", "블루투스 검색 실패 (코드 $errorCode)", errorCode) }
            }
        }
        val settings = ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build()
        scanner.startScan(null, settings, callback)
        main.postDelayed({
            runCatching { scanner.stopScan(callback) }
            if (done) return@postDelayed
            done = true
            Log.i(TAG, "scan: ${found.size} camera(s)")
            result.success(found.values.toList())
        }, timeoutMs.toLong())
    }

    // ---- bonding ----

    /** Bonds with the camera (the 6-digit comparison); true once bonded. */
    private fun bond(call: MethodCall, result: MethodChannel.Result) {
        if (!ready(result)) return
        val device = device(call) ?: return result.error("missing", "카메라 주소가 없습니다", null)
        if (device.bondState == BluetoothDevice.BOND_BONDED) return result.success(true)
        val timeoutMs = (call.argument<Int>("timeoutMs") ?: 60_000).toLong()
        var answered = false
        lateinit var receiver: BroadcastReceiver
        fun answer(bonded: Boolean) {
            if (answered) return
            answered = true
            runCatching { activity.unregisterReceiver(receiver) }
            result.success(bonded)
        }
        receiver = object : BroadcastReceiver() {
            override fun onReceive(c: Context, intent: Intent) {
                @Suppress("DEPRECATION")
                val d = intent.getParcelableExtra<BluetoothDevice>(BluetoothDevice.EXTRA_DEVICE)
                if (d?.address != device.address) return
                when (intent.getIntExtra(BluetoothDevice.EXTRA_BOND_STATE, BluetoothDevice.ERROR)) {
                    BluetoothDevice.BOND_BONDED -> answer(true)
                    BluetoothDevice.BOND_NONE -> answer(false)
                }
            }
        }
        // A system broadcast from the Bluetooth stack: the receiver has to be exported.
        val filter = IntentFilter(BluetoothDevice.ACTION_BOND_STATE_CHANGED)
        if (Build.VERSION.SDK_INT >= 33) {
            activity.registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            activity.registerReceiver(receiver, filter)
        }
        if (device.bondState != BluetoothDevice.BOND_BONDING && !device.createBond()) {
            return answer(device.bondState == BluetoothDevice.BOND_BONDED)
        }
        main.postDelayed({ answer(device.bondState == BluetoothDevice.BOND_BONDED) }, timeoutMs)
    }

    // ---- link ----

    private var connectResult: MethodChannel.Result? = null
    private var discoveryAttempt = 0
    private var discoveryStarted = false

    /** Starts service discovery once per connect. */
    private fun discover(g: BluetoothGatt) {
        if (connectResult == null || discoveryStarted) return
        discoveryStarted = true
        g.discoverServices()
    }

    private val callback = object : BluetoothGattCallback() {
        override fun onConnectionStateChange(g: BluetoothGatt, status: Int, newState: Int) {
            main.post {
                if (g !== gatt) return@post
                Log.i(TAG, "link state $newState (status $status)")
                if (newState == BluetoothProfile.STATE_CONNECTED && status == BluetoothGatt.GATT_SUCCESS) {
                    // A larger MTU first: a restore frame is 130 bytes (fujikit §3.7).
                    // Some phones never answer the MTU request; discover anyway.
                    if (!g.requestMtu(MTU)) {
                        discover(g)
                    } else {
                        main.postDelayed({ if (g === gatt) discover(g) }, 3000)
                    }
                } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                    connectResult?.error("gatt", "카메라와 연결하지 못했습니다 (status $status)", status)
                    connectResult = null
                    failPending("notConnected", "카메라 연결이 끊겼습니다 (status $status)", status)
                    close()
                    methods.invokeMethod("disconnected", mapOf("status" to status))
                }
            }
        }

        override fun onMtuChanged(g: BluetoothGatt, mtu: Int, status: Int) {
            main.post {
                if (g !== gatt) return@post
                Log.i(TAG, "MTU $mtu (status $status)")
                discover(g)
            }
        }

        override fun onServicesDiscovered(g: BluetoothGatt, status: Int) {
            main.post {
                if (g !== gatt) return@post
                val result = connectResult ?: return@post
                val services = g.services.map { it.uuid.toString() }
                // Right after a reconnect Android may hand back a stale, empty
                // list: clear its cache and discover again.
                if (services.isEmpty() && discoveryAttempt < DISCOVERY_ATTEMPTS) {
                    discoveryAttempt++
                    runCatching { g.javaClass.getMethod("refresh").invoke(g) }
                    main.postDelayed({ if (g === gatt) g.discoverServices() }, 600)
                    return@post
                }
                connectResult = null
                if (status != BluetoothGatt.GATT_SUCCESS) {
                    return@post result.error("gatt", "서비스를 찾지 못했습니다 (status $status)", status)
                }
                result.success(services)
            }
        }

        @Deprecated("Used before Android 13")
        @Suppress("DEPRECATION")
        override fun onCharacteristicRead(g: BluetoothGatt, c: BluetoothGattCharacteristic, status: Int) {
            if (Build.VERSION.SDK_INT < 33) finish(g, status, c.value)
        }

        override fun onCharacteristicRead(
            g: BluetoothGatt,
            c: BluetoothGattCharacteristic,
            value: ByteArray,
            status: Int,
        ) = finish(g, status, value)

        override fun onCharacteristicWrite(g: BluetoothGatt, c: BluetoothGattCharacteristic, status: Int) =
            finish(g, status, null)

        override fun onDescriptorWrite(g: BluetoothGatt, d: BluetoothGattDescriptor, status: Int) =
            finish(g, status, null)

        @Deprecated("Used before Android 13")
        @Suppress("DEPRECATION")
        override fun onCharacteristicChanged(g: BluetoothGatt, c: BluetoothGattCharacteristic) {
            if (Build.VERSION.SDK_INT < 33) deliver(g, c.uuid, c.value ?: ByteArray(0))
        }

        override fun onCharacteristicChanged(g: BluetoothGatt, c: BluetoothGattCharacteristic, value: ByteArray) =
            deliver(g, c.uuid, value)
    }

    private fun deliver(g: BluetoothGatt, uuid: UUID, value: ByteArray) {
        val copy = value.copyOf()
        main.post {
            if (g !== gatt) return@post
            methods.invokeMethod("value", mapOf("char" to uuid.toString(), "value" to copy))
        }
    }

    private fun finish(g: BluetoothGatt, status: Int, value: ByteArray?) {
        val copy = value?.copyOf()
        main.post {
            if (g !== gatt) return@post
            val p = pending ?: return@post
            pending = null
            main.removeCallbacks(p.timeout)
            if (status == BluetoothGatt.GATT_SUCCESS) {
                p.result.success(copy)
            } else {
                p.result.error("gatt", "${p.name} 실패 (status $status)", status)
            }
        }
    }

    private fun failPending(code: String, message: String, details: Any?) {
        val p = pending ?: return
        pending = null
        main.removeCallbacks(p.timeout)
        p.result.error(code, message, details)
    }

    /** Opens the link, asks for a larger MTU and discovers services; returns their UUIDs. */
    private fun connect(call: MethodCall, result: MethodChannel.Result) {
        if (!ready(result)) return
        val device = device(call) ?: return result.error("missing", "카메라 주소가 없습니다", null)
        close()
        val timeoutMs = (call.argument<Int>("timeoutMs") ?: 30_000).toLong()
        connectResult = result
        discoveryAttempt = 0
        discoveryStarted = false
        val g = if (Build.VERSION.SDK_INT >= 23) {
            device.connectGatt(activity, false, callback, BluetoothDevice.TRANSPORT_LE)
        } else {
            device.connectGatt(activity, false, callback)
        }
        if (g == null) {
            connectResult = null
            return result.error("gatt", "블루투스 연결을 시작하지 못했습니다", null)
        }
        gatt = g
        main.postDelayed({
            if (connectResult !== result) return@postDelayed
            connectResult = null
            close()
            result.error("timeout", "카메라가 답하지 않습니다", null)
        }, timeoutMs)
    }

    private fun close() {
        val g = gatt ?: return
        gatt = null
        runCatching { g.disconnect() }
        runCatching { g.close() }
        failPending("notConnected", "연결을 닫았습니다", null)
    }

    // ---- characteristics ----

    private fun characteristic(call: MethodCall, result: MethodChannel.Result): Pair<BluetoothGatt, BluetoothGattCharacteristic>? {
        val g = gatt ?: return null.also { result.error("notConnected", "카메라와 연결돼 있지 않습니다", null) }
        if (pending != null) return null.also { result.error("busy", "다른 블루투스 작업이 진행 중입니다", null) }
        val service = call.argument<String>("service")?.let(UUID::fromString)
        val char = call.argument<String>("char")?.let(UUID::fromString)
        val c = service?.let { g.getService(it) }?.getCharacteristic(char)
            ?: return null.also { result.error("missing", "카메라에 $char 특성이 없습니다", null) }
        return g to c
    }

    /** Starts one operation; [start] returns whether Android accepted it. */
    private fun run(name: String, result: MethodChannel.Result, start: () -> Boolean) {
        val timeout = Runnable {
            if (pending?.result === result) failPending("timeout", "$name: 카메라가 답하지 않습니다", null)
        }
        pending = Pending(name, result, timeout)
        if (!start()) {
            pending = null
            return result.error("busy", "$name 을 시작하지 못했습니다", null)
        }
        main.postDelayed(timeout, OP_TIMEOUT_MS)
    }

    private fun read(call: MethodCall, result: MethodChannel.Result) {
        val (g, c) = characteristic(call, result) ?: return
        run("읽기 ${c.uuid}", result) { g.readCharacteristic(c) }
    }

    private fun write(call: MethodCall, result: MethodChannel.Result) {
        val (g, c) = characteristic(call, result) ?: return
        val value = call.argument<ByteArray>("value") ?: ByteArray(0)
        run("쓰기 ${c.uuid}", result) {
            if (Build.VERSION.SDK_INT >= 33) {
                g.writeCharacteristic(c, value, BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT) == 0
            } else {
                @Suppress("DEPRECATION")
                c.writeType = BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT
                @Suppress("DEPRECATION")
                c.value = value
                @Suppress("DEPRECATION")
                g.writeCharacteristic(c)
            }
        }
    }

    /** Turns indications (where offered) or notifications on or off. */
    private fun subscribe(call: MethodCall, result: MethodChannel.Result) {
        val (g, c) = characteristic(call, result) ?: return
        val enable = call.argument<Boolean>("enable") ?: true
        if (!g.setCharacteristicNotification(c, enable)) {
            return result.error("gatt", "${c.uuid} 알림을 켜지 못했습니다", null)
        }
        val cccd = c.getDescriptor(CCCD)
            ?: return result.error("missing", "${c.uuid} 에 알림 설정이 없습니다", null)
        val indicate = c.properties and BluetoothGattCharacteristic.PROPERTY_INDICATE != 0
        val value = when {
            !enable -> BluetoothGattDescriptor.DISABLE_NOTIFICATION_VALUE
            indicate -> BluetoothGattDescriptor.ENABLE_INDICATION_VALUE
            else -> BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
        }
        run("알림 ${c.uuid}", result) {
            if (Build.VERSION.SDK_INT >= 33) {
                g.writeDescriptor(cccd, value) == 0
            } else {
                @Suppress("DEPRECATION")
                cccd.value = value
                @Suppress("DEPRECATION")
                g.writeDescriptor(cccd)
            }
        }
    }

    /** Called when the activity ends: drops the link and answers what is waiting. */
    fun dispose() {
        pendingAccess?.success(false)
        pendingAccess = null
        connectResult?.error("notConnected", "앱이 닫혔습니다", null)
        connectResult = null
        close()
    }
}
