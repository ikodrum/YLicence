package com.fouassi.ylicence

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.fouassi.ylicence/notifications"
        private const val SCANNER_CHANNEL = "com.fouassi.ylicence/scanner"
        private const val REQ_POST_NOTIFICATIONS = 4201
        private const val REQ_SCAN_CODE = 5302
    }

    private var methodChannel: MethodChannel? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingScanResult: MethodChannel.Result? = null
    private var initialOpenSection: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        initialOpenSection = intent?.getStringExtra(AlertNotificationHelper.EXTRA_OPEN_SECTION)
        AlertNotificationHelper.ensureChannel(this)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val section = intent.getStringExtra(AlertNotificationHelper.EXTRA_OPEN_SECTION)
        if (!section.isNullOrEmpty()) {
            initialOpenSection = section
            methodChannel?.invokeMethod("onNotificationTap", section)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = channel

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "hasPermission" -> {
                    result.success(AlertNotificationHelper.hasNotificationPermission(this))
                }
                "requestPermission" -> {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                        result.success(AlertNotificationHelper.hasNotificationPermission(this))
                    } else if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                        PackageManager.PERMISSION_GRANTED
                    ) {
                        result.success(true)
                    } else {
                        pendingPermissionResult?.success(false)
                        pendingPermissionResult = result
                        requestPermissions(
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            REQ_POST_NOTIFICATIONS,
                        )
                    }
                }
                "showNotification" -> {
                    val id = call.argument<Int>("id") ?: 1
                    val title = call.argument<String>("title").orEmpty()
                    val body = call.argument<String>("body").orEmpty()
                    AlertNotificationHelper.showNotification(this, id, title, body)
                    result.success(true)
                }
                "syncScheduledNotifications" -> {
                    val items = call.argument<List<Map<String, Any?>>>("items") ?: emptyList()
                    AlertNotificationHelper.syncScheduled(this, items)
                    result.success(true)
                }
                "cancelAllNotifications" -> {
                    AlertNotificationHelper.cancelAll(this)
                    result.success(true)
                }
                "consumeInitialSection" -> {
                    val section = initialOpenSection
                    initialOpenSection = null
                    result.success(section)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SCANNER_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scan" -> {
                        pendingScanResult?.success(null)
                        pendingScanResult = result
                        val title = call.argument<String>("title") ?: "Scanner"
                        val mode = call.argument<String>("mode") ?: "barcode"
                        try {
                            val intent = Intent(this, ScannerActivity::class.java).apply {
                                putExtra(ScannerActivity.EXTRA_TITLE, title)
                                putExtra(ScannerActivity.EXTRA_MODE, mode)
                            }
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, REQ_SCAN_CODE)
                        } catch (t: Throwable) {
                            pendingScanResult = null
                            result.error("SCANNER_ERROR", t.localizedMessage, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_SCAN_CODE) {
            val value = if (resultCode == Activity.RESULT_OK) {
                data?.getStringExtra(ScannerActivity.EXTRA_RESULT_VALUE)
            } else {
                null
            }
            pendingScanResult?.success(value)
            pendingScanResult = null
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_POST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }
}
