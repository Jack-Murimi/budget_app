package com.budgetapp.budget_app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.database.Cursor
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class SmsBridge(private val activity: FlutterFragmentActivity) {
    companion object {
        const val SMS_PERMISSION_REQUEST_CODE = 4207
    }

    private val smsChannel = "budget_app/sms"
    private val smsExecutorLazy = lazy { Executors.newSingleThreadExecutor() }
    private val smsExecutor by smsExecutorLazy
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingPermissionResult: MethodChannel.Result? = null

    fun registerChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, smsChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getEdition" -> result.success("full")
                    "isSmsInboxSupported" -> result.success(true)
                    "checkSmsPermission" -> {
                        result.success(if (hasSmsPermission()) "granted" else "denied")
                    }
                    "requestSmsPermission" -> {
                        if (hasSmsPermission()) {
                            result.success("granted")
                        } else {
                            pendingPermissionResult?.success("denied")
                            pendingPermissionResult = result
                            ActivityCompat.requestPermissions(
                                activity,
                                arrayOf(Manifest.permission.READ_SMS),
                                SMS_PERMISSION_REQUEST_CODE,
                            )
                        }
                    }
                    "openAppSettings" -> {
                        val intent = Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.fromParts("package", activity.packageName, null),
                        )
                        activity.startActivity(intent)
                        result.success(true)
                    }
                    "readFinancialSms" -> {
                        if (!hasSmsPermission()) {
                            result.error(
                                "PERMISSION_DENIED",
                                "READ_SMS permission not granted",
                                null,
                            )
                        } else {
                            val sinceMillis = (call.argument<Number>("sinceMillis"))?.toLong()
                            val limit = ((call.argument<Number>("limit"))?.toInt() ?: 500)
                                .coerceIn(1, 2000)
                            val queryAllSenders =
                                call.argument<Boolean>("queryAllSenders") ?: false
                            smsExecutor.execute {
                                try {
                                    val messages = readFinancialSmsMessages(
                                        sinceMillis = sinceMillis,
                                        limit = limit,
                                        queryAllSenders = queryAllSenders,
                                    )
                                    mainHandler.post { result.success(messages) }
                                } catch (e: Exception) {
                                    mainHandler.post {
                                        result.error("SMS_ERROR", e.message, null)
                                    }
                                }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != SMS_PERMISSION_REQUEST_CODE) return false
        val pending = pendingPermissionResult ?: return true
        pendingPermissionResult = null

        val status = if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            "granted"
        } else if (!ActivityCompat.shouldShowRequestPermissionRationale(
                activity,
                Manifest.permission.READ_SMS,
            )
        ) {
            "permanently_denied"
        } else {
            "denied"
        }
        pending.success(status)
        return true
    }

    private fun hasSmsPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            activity,
            Manifest.permission.READ_SMS,
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun readFinancialSmsMessages(
        sinceMillis: Long?,
        limit: Int,
        queryAllSenders: Boolean,
    ): List<Map<String, Any>> {
        val messages = mutableListOf<Map<String, Any>>()
        val uri = Uri.parse("content://sms/inbox")
        val projection = arrayOf("_id", "address", "body", "date")

        val clauses = mutableListOf<String>()
        val args = mutableListOf<String>()

        if (sinceMillis != null && sinceMillis > 0L) {
            clauses.add("date >= ?")
            args.add(sinceMillis.toString())
        }
        if (!queryAllSenders) {
            clauses.add(
                "(UPPER(address) LIKE ? OR UPPER(address) LIKE ? OR UPPER(address) LIKE ? " +
                    "OR UPPER(body) LIKE ? OR UPPER(body) LIKE ? OR UPPER(body) LIKE ? " +
                    "OR UPPER(body) LIKE ? OR UPPER(body) LIKE ?)",
            )
            args.addAll(
                listOf(
                    "%MPESA%",
                    "%M-PESA%",
                    "%AIRTEL%",
                    "%MPESA%",
                    "%M-PESA%",
                    "%AIRTEL%",
                    "%CONFIRMED%",
                    "%TID:%",
                ),
            )
        }

        val selection = if (clauses.isEmpty()) null else clauses.joinToString(" AND ")
        val selectionArgs = if (args.isEmpty()) null else args.toTypedArray()

        // Cap rows in Kotlin rather than appending LIMIT to sortOrder to avoid OEM crashes.
        val cursor: Cursor? = activity.contentResolver.query(
            uri,
            projection,
            selection,
            selectionArgs,
            "date DESC",
        )
        cursor?.use { c ->
            val idIdx = c.getColumnIndex("_id")
            val addrIdx = c.getColumnIndex("address")
            val bodyIdx = c.getColumnIndex("body")
            val dateIdx = c.getColumnIndex("date")
            while (c.moveToNext() && messages.size < limit) {
                val id = if (idIdx >= 0) (c.getString(idIdx) ?: "") else ""
                val address = if (addrIdx >= 0) (c.getString(addrIdx) ?: "") else ""
                val body = if (bodyIdx >= 0) (c.getString(bodyIdx) ?: "") else ""
                val date = if (dateIdx >= 0) c.getLong(dateIdx) else 0L
                messages.add(
                    mapOf(
                        "id" to id,
                        "address" to address,
                        "body" to body,
                        "date" to date,
                    ),
                )
            }
        }
        return messages
    }

    fun shutdown() {
        pendingPermissionResult = null
        if (smsExecutorLazy.isInitialized()) {
            smsExecutor.shutdown()
        }
    }
}
