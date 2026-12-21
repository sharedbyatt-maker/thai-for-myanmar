package com.sharedbyatt.thaiformyanmar

import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.ResultReceiver
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private lateinit var push: PushControls
    override fun onFlutterUiDisplayed() {
        super.onFlutterUiDisplayed()
        finishStartup(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (!intent.hasExtra(StartupActivity.DISPLAYED_RECEIVER)) return
        if (flutterEngine?.renderer?.isDisplayingFlutterUi == true) {
            finishStartup(intent)
        } else {
            setIntent(intent)
        }
    }

    private fun finishStartup(intent: Intent) {
        @Suppress("DEPRECATION")
        val startup = intent.getParcelableExtra<ResultReceiver>(StartupActivity.DISPLAYED_RECEIVER)
        intent.removeExtra(StartupActivity.DISPLAYED_RECEIVER)
        startup?.send(0, null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        push = PushControls(this)
        val reminder = DailyReminderScheduler(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "chang.thai/controls")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "versionCode" -> {
                        val info = packageManager.getPackageInfo(packageName, 0)
                        @Suppress("DEPRECATION")
                        result.success(if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong())
                    }
                    "notificationsAvailable" -> result.success(push.available)
                    "notificationsEnabled" -> result.success(push.enabled)
                    "setNotificationsEnabled" -> push.setEnabled(call.arguments == true, result)
                    "scheduleDailyReminder" -> {
                        val args = call.arguments as? Map<*, *>
                        val hour = (args?.get("hour") as? Number)?.toInt() ?: 20
                        val minute = (args?.get("minute") as? Number)?.toInt() ?: 0
                        val title = args?.get("title") as? String ?: DailyReminderReceiver.DEFAULT_TITLE
                        val body = args?.get("body") as? String ?: DailyReminderReceiver.DEFAULT_BODY
                        reminder.schedule(hour, minute, title, body)
                        result.success(null)
                    }
                    "cancelDailyReminder" -> {
                        reminder.cancel()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (::push.isInitialized) {
            push.onPermission(requestCode, grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        }
    }
}
