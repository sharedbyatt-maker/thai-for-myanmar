package com.sharedbyatt.thaiformyanmar

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import java.util.Calendar

class DailyReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission("android.permission.POST_NOTIFICATIONS") !=
                PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ENABLED, true)) return

        val title = intent.getStringExtra(EXTRA_TITLE)
            ?: prefs.getString(KEY_TITLE, DEFAULT_TITLE)
            ?: DEFAULT_TITLE
        val body = intent.getStringExtra(EXTRA_BODY)
            ?: prefs.getString(KEY_BODY, DEFAULT_BODY)
            ?: DEFAULT_BODY

        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        ensureChannel(manager)

        val launch = Intent(context, StartupActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val tapIntent = PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= 26) {
            android.app.Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            android.app.Notification.Builder(context)
        }
        val notification = builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(android.app.Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(tapIntent)
            .build()

        manager.notify(NOTIFICATION_ID, notification)
    }

    companion object {
        const val CHANNEL_ID = "chang_thai_daily_reminders"
        const val NOTIFICATION_ID = 2008
        const val PREFS_NAME = "chang_thai_daily_reminder"
        const val KEY_ENABLED = "enabled"
        const val KEY_TITLE = "title"
        const val KEY_BODY = "body"
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val DEFAULT_TITLE = "\uD83D\uDC18 \u1012\u102E\u1014\u1031\u1037 \u1011\u102D\u102F\u1004\u103A\u1038\u1005\u1000\u102C\u1038 \u1042 \u1019\u102D\u1014\u1005\u103A \u101C\u1031\u1037\u1000\u103B\u1004\u103A\u1037\u1019\u101A\u103A"
        const val DEFAULT_BODY = "\u1014\u1031\u1037\u1005\u1009\u103A\u101E\u102F\u1036\u1038 \u1011\u102D\u102F\u1004\u103A\u1038\u1005\u1000\u102C\u1038\u101C\u1031\u1038\u1010\u103D\u1031 \u1019\u1019\u1031\u1037\u1021\u1031\u102C\u1004\u103A \u101E\u1004\u103A\u1001\u1014\u103A\u1038\u1005\u102C\u1010\u102D\u102F \u1041 \u1001\u102F \u101D\u1004\u103A\u101C\u1031\u1037\u1000\u103B\u1004\u103A\u1037\u101C\u102D\u102F\u1000\u103A\u1015\u102B\u104B"

        fun ensureChannel(manager: NotificationManager) {
            if (Build.VERSION.SDK_INT >= 26) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "Daily Learning Reminders",
                    NotificationManager.IMPORTANCE_DEFAULT,
                )
                manager.createNotificationChannel(channel)
            }
        }
    }
}

class DailyReminderScheduler(private val context: Context) {
    fun schedule(hour: Int, minute: Int, title: String, body: String) {
        val prefs = context.getSharedPreferences(
            DailyReminderReceiver.PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        prefs.edit()
            .putBoolean(DailyReminderReceiver.KEY_ENABLED, true)
            .putString(DailyReminderReceiver.KEY_TITLE, title)
            .putString(DailyReminderReceiver.KEY_BODY, body)
            .apply()

        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        DailyReminderReceiver.ensureChannel(manager)

        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, DailyReminderReceiver::class.java).apply {
            putExtra(DailyReminderReceiver.EXTRA_TITLE, title)
            putExtra(DailyReminderReceiver.EXTRA_BODY, body)
        }
        val pending = PendingIntent.getBroadcast(
            context,
            DailyReminderReceiver.NOTIFICATION_ID,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val next = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }
        alarm.setInexactRepeating(
            AlarmManager.RTC_WAKEUP,
            next.timeInMillis,
            AlarmManager.INTERVAL_DAY,
            pending,
        )
    }

    fun cancel() {
        val prefs = context.getSharedPreferences(
            DailyReminderReceiver.PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        prefs.edit().putBoolean(DailyReminderReceiver.KEY_ENABLED, false).apply()

        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, DailyReminderReceiver::class.java)
        val pending = PendingIntent.getBroadcast(
            context,
            DailyReminderReceiver.NOTIFICATION_ID,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarm.cancel(pending)
    }
}

class DailyReminderBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return
        val prefs = context.getSharedPreferences(
            DailyReminderReceiver.PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        if (!prefs.getBoolean(DailyReminderReceiver.KEY_ENABLED, true)) return
        val title = prefs.getString(
            DailyReminderReceiver.KEY_TITLE,
            DailyReminderReceiver.DEFAULT_TITLE,
        ) ?: DailyReminderReceiver.DEFAULT_TITLE
        val body = prefs.getString(
            DailyReminderReceiver.KEY_BODY,
            DailyReminderReceiver.DEFAULT_BODY,
        ) ?: DailyReminderReceiver.DEFAULT_BODY
        DailyReminderScheduler(context).schedule(20, 0, title, body)
    }
}
