package com.budgetapp.budget_app

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val securityChannel = "budget_app/security"
    private val deepLinkChannel = "budget_app/deep_link"
    private val widgetChannel = "budget_app/widget"
    private var pendingLink: String? = null
    private var eventSink: EventChannel.EventSink? = null
    private val smsBridge by lazy { SmsBridge(this) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        smsBridge.registerChannel(flutterEngine)

        // Security: FLAG_SECURE
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, securityChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setSecureFlag" -> {
                        val enable = call.argument<Boolean>("enable") ?: false
                        if (enable) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // Widget data: Dart writes spend+balance, we refresh all widget instances
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, widgetChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateWidgetData" -> {
                        val manager = AppWidgetManager.getInstance(applicationContext)
                        val ids = manager.getAppWidgetIds(
                            ComponentName(applicationContext, BudgetWidget::class.java)
                        )
                        for (id in ids) {
                            BudgetWidget.updateWidget(applicationContext, manager, id)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // Deep links: stream initial + new intents to Dart
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, deepLinkChannel)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
                    eventSink = sink
                    pendingLink?.let { sink?.success(it); pendingLink = null }
                }
                override fun onCancel(arguments: Any?) { eventSink = null }
            })

        // Capture launch intent
        extractDeepLink(intent)?.let { pendingLink = it }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (smsBridge.onRequestPermissionsResult(requestCode, permissions, grantResults)) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractDeepLink(intent)?.let { link ->
            if (eventSink != null) eventSink?.success(link)
            else pendingLink = link
        }
    }

    override fun onDestroy() {
        smsBridge.shutdown()
        super.onDestroy()
    }

    private fun extractDeepLink(intent: Intent?): String? {
        if (intent?.action == Intent.ACTION_SEND &&
            intent.type?.startsWith("text/") == true
        ) {
            val sharedText = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()
            if (!sharedText.isNullOrEmpty()) {
                return Uri.Builder()
                    .scheme("smartpesa")
                    .authority("share_text")
                    .appendQueryParameter("text", sharedText)
                    .build()
                    .toString()
            }
        }
        return intent?.data?.toString()
    }
}
