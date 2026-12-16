package dev.supsuphae.recipe_slot_manager

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var ptpChannel: PtpChannel? = null
    private var ocrChannel: OcrChannel? = null
    private var photoChannel: PhotoChannel? = null
    private var geocoderChannel: GeocoderChannel? = null
    private var locationChannel: LocationChannel? = null
    private var bleChannel: BleChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = PtpChannel(applicationContext)
        ptpChannel = channel
        val ptpMethods = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PtpChannel.CHANNEL)
        ptpMethods.setMethodCallHandler(channel)
        channel.onDetached = { ptpMethods.invokeMethod("detached", null) }
        channel.onAttached = { ptpMethods.invokeMethod("attached", null) }
        val ocr = OcrChannel()
        ocrChannel = ocr
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OcrChannel.CHANNEL)
            .setMethodCallHandler(ocr)
        val photos = PhotoChannel(this)
        photoChannel = photos
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PhotoChannel.CHANNEL)
            .setMethodCallHandler(photos)
        val geocoder = GeocoderChannel(applicationContext)
        geocoderChannel = geocoder
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, GeocoderChannel.CHANNEL)
            .setMethodCallHandler(geocoder)
        val location = LocationChannel(this)
        locationChannel = location
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LocationChannel.CHANNEL)
            .setMethodCallHandler(location)
        val bleMethods = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BleChannel.CHANNEL)
        val ble = BleChannel(this, bleMethods)
        bleChannel = ble
        bleMethods.setMethodCallHandler(ble)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (photoChannel?.onPermissionResult(requestCode) == true) return
        if (locationChannel?.onPermissionResult(requestCode) == true) return
        if (bleChannel?.onPermissionResult(requestCode) == true) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    @Deprecated("FlutterActivity still forwards this callback instead of the Activity Result API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (photoChannel?.onActivityResult(requestCode, resultCode, data) == true) return
        if (bleChannel?.onActivityResult(requestCode) == true) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        ptpChannel?.dispose()
        ptpChannel = null
        ocrChannel?.dispose()
        ocrChannel = null
        photoChannel?.dispose()
        photoChannel = null
        geocoderChannel?.dispose()
        geocoderChannel = null
        locationChannel?.dispose()
        locationChannel = null
        bleChannel?.dispose()
        bleChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
