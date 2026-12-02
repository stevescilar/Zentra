package com.zentra.zentra

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Telephony
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val methodChannelName = "com.zentra.zentra/sms"
    private val eventChannelName = "com.zentra.zentra/sms_stream"
    private val smsPermissionRequestCode = 4401

    private var eventSink: EventChannel.EventSink? = null
    private var smsReceiver: BroadcastReceiver? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermissions" -> {
                        result.success(hasSmsPermissions())
                    }
                    "requestPermissions" -> {
                        if (hasSmsPermissions()) {
                            registerSmsReceiver()
                            result.success(true)
                        } else {
                            pendingPermissionResult?.error(
                                "CANCELLED",
                                "Replaced by a newer permission request",
                                null
                            )
                            pendingPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(
                                    Manifest.permission.READ_SMS,
                                    Manifest.permission.RECEIVE_SMS
                                ),
                                smsPermissionRequestCode
                            )
                        }
                    }
                    "readInbox" -> {
                        if (!hasReadSmsPermission()) {
                            result.error("PERMISSION_DENIED", "READ_SMS permission not granted", null)
                            return@setMethodCallHandler
                        }
                        val sinceMillis = call.argument<Number>("sinceMillis")?.toLong() ?: 0L
                        val limit = call.argument<Int>("limit") ?: 150
                        result.success(readInboxSms(sinceMillis, limit))
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    registerSmsReceiver()
                }

                override fun onCancel(arguments: Any?) {
                    unregisterSmsReceiver()
                    eventSink = null
                }
            })
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (requestCode == smsPermissionRequestCode) {
            val granted = hasSmsPermissions()
            if (granted) {
                registerSmsReceiver()
            }
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    private fun hasReadSmsPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.READ_SMS
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun hasSmsPermissions(): Boolean {
        val receiveGranted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECEIVE_SMS
        ) == PackageManager.PERMISSION_GRANTED
        return hasReadSmsPermission() && receiveGranted
    }

    private fun readInboxSms(sinceMillis: Long, limit: Int): List<Map<String, Any>> {
        val messages = mutableListOf<Map<String, Any>>()
        val projection = arrayOf(
            Telephony.Sms._ID,
            Telephony.Sms.ADDRESS,
            Telephony.Sms.BODY,
            Telephony.Sms.DATE
        )
        val selection = if (sinceMillis > 0L) "${Telephony.Sms.DATE} >= ?" else null
        val selectionArgs = if (sinceMillis > 0L) arrayOf(sinceMillis.toString()) else null
        val sortOrder = "${Telephony.Sms.DATE} DESC"

        contentResolver.query(
            Telephony.Sms.Inbox.CONTENT_URI,
            projection,
            selection,
            selectionArgs,
            sortOrder
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndex(Telephony.Sms._ID)
            val addrIdx = cursor.getColumnIndex(Telephony.Sms.ADDRESS)
            val bodyIdx = cursor.getColumnIndex(Telephony.Sms.BODY)
            val dateIdx = cursor.getColumnIndex(Telephony.Sms.DATE)

            var count = 0
            while (cursor.moveToNext() && count < limit) {
                val id = if (idIdx >= 0) cursor.getString(idIdx) ?: "" else ""
                val address = if (addrIdx >= 0) cursor.getString(addrIdx) ?: "" else ""
                val body = if (bodyIdx >= 0) cursor.getString(bodyIdx) ?: "" else ""
                val date = if (dateIdx >= 0) cursor.getLong(dateIdx) else 0L

                if (body.isNotBlank()) {
                    messages.add(
                        mapOf(
                            "id" to id,
                            "address" to address,
                            "body" to body,
                            "date" to date
                        )
                    )
                    count++
                }
            }
        }
        return messages
    }

    private fun registerSmsReceiver() {
        if (smsReceiver != null || !hasSmsPermissions()) return

        smsReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
                val msgs = Telephony.Sms.Intents.getMessagesFromIntent(intent)
                if (msgs.isNullOrEmpty()) return

                val grouped = linkedMapOf<String, StringBuilder>()
                var latestTimestamp = System.currentTimeMillis()
                for (sms in msgs) {
                    val sender = sms.displayOriginatingAddress ?: "Unknown"
                    val part = sms.displayMessageBody ?: ""
                    grouped.getOrPut(sender) { StringBuilder() }.append(part)
                    if (sms.timestampMillis > 0) {
                        latestTimestamp = sms.timestampMillis
                    }
                }

                for ((sender, bodyBuilder) in grouped) {
                    val body = bodyBuilder.toString()
                    eventSink?.success(
                        mapOf(
                            "id" to "live_${latestTimestamp}_${sender.hashCode()}",
                            "address" to sender,
                            "body" to body,
                            "date" to latestTimestamp
                        )
                    )
                }
            }
        }

        val filter = IntentFilter(Telephony.Sms.Intents.SMS_RECEIVED_ACTION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(smsReceiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(smsReceiver, filter)
        }
    }

    private fun unregisterSmsReceiver() {
        smsReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: IllegalArgumentException) {
            }
        }
        smsReceiver = null
    }

    override fun onDestroy() {
        unregisterSmsReceiver()
        super.onDestroy()
    }
}
