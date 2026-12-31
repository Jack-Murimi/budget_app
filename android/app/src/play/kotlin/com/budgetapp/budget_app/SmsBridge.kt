package com.budgetapp.budget_app

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class SmsBridge(@Suppress("UNUSED_PARAMETER") private val activity: FlutterFragmentActivity) {
    private val smsChannel = "budget_app/sms"

    fun registerChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, smsChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getEdition" -> result.success("play")
                    "isSmsInboxSupported" -> result.success(false)
                    "checkSmsPermission", "requestSmsPermission" ->
                        result.success("unsupported")
                    else -> result.notImplemented()
                }
            }
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean = false

    fun shutdown() {}
}
