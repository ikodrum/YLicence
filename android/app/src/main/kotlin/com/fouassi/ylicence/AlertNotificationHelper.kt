package com.fouassi.ylicence

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

object AlertNotificationHelper {
    const val CHANNEL_ID = "ylicence_alerts"
    const val CHANNEL_NAME = "Alertes d'échéance"
    const val CHANNEL_DESC = "Notifications pour les licences, renouvellements et garanties arrivant à échéance."
    const val EXTRA_OPEN_SECTION = "open_section"
    private const val PREFS_NAME = "ylicence_notifications"
    private const val KEY_SCHEDULED = "scheduled_items"

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    CHANNEL_NAME,
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = CHANNEL_DESC
                    enableLights(true)
                    lightColor = Color.parseColor("#4F46E5")
                    enableVibration(true)
                }
                manager.createNotificationChannel(channel)
            }
        }
    }

    fun hasNotificationPermission(context: Context): Boolean {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!manager.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            return context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        }
        return true
    }

    fun showNotification(
        context: Context,
        id: Int,
        title: String,
        body: String,
    ) {
        if (!hasNotificationPermission(context)) return
        ensureChannel(context)

        val tapIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_OPEN_SECTION, "alerts")
        }
        val tapPending = PendingIntent.getActivity(
            context,
            id,
            tapIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        val notification = builder
            .setSmallIcon(R.drawable.ic_stat_ylicence)
            .setColor(Color.parseColor("#4F46E5"))
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(tapPending)
            .build()

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(id, notification)
    }

    fun syncScheduled(context: Context, items: List<Map<String, Any?>>) {
        cancelAllScheduled(context)
        if (items.isEmpty()) return

        val now = System.currentTimeMillis()
        val stored = JSONArray()
        for (item in items) {
            val id = (item["id"] as? Number)?.toInt() ?: continue
            val triggerAt = (item["triggerAtMillis"] as? Number)?.toLong() ?: continue
            val title = (item["title"] as? String).orEmpty()
            val body = (item["body"] as? String).orEmpty()
            if (triggerAt <= now || title.isEmpty()) continue

            scheduleAlarm(context, id, triggerAt, title, body)
            stored.put(
                JSONObject().apply {
                    put("id", id)
                    put("triggerAtMillis", triggerAt)
                    put("title", title)
                    put("body", body)
                },
            )
        }

        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SCHEDULED, stored.toString())
            .apply()
    }

    fun cancelAllScheduled(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_SCHEDULED, null)
        if (!raw.isNullOrEmpty()) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            try {
                val arr = JSONArray(raw)
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    val id = obj.optInt("id", -1)
                    if (id >= 0) {
                        val pi = createAlarmPendingIntent(context, id, "", "")
                        alarmManager.cancel(pi)
                        pi.cancel()
                    }
                }
            } catch (_: Exception) {
            }
        }
        prefs.edit().remove(KEY_SCHEDULED).apply()
    }

    fun cancelAll(context: Context) {
        cancelAllScheduled(context)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancelAll()
    }

    fun rescheduleFromStorage(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_SCHEDULED, null) ?: return
        val now = System.currentTimeMillis()
        try {
            val arr = JSONArray(raw)
            val kept = JSONArray()
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val id = obj.optInt("id", -1)
                val triggerAt = obj.optLong("triggerAtMillis", 0L)
                val title = obj.optString("title", "")
                val body = obj.optString("body", "")
                if (id >= 0 && triggerAt > now && title.isNotEmpty()) {
                    scheduleAlarm(context, id, triggerAt, title, body)
                    kept.put(obj)
                }
            }
            prefs.edit().putString(KEY_SCHEDULED, kept.toString()).apply()
        } catch (_: Exception) {
        }
    }

    private fun scheduleAlarm(
        context: Context,
        id: Int,
        triggerAtMillis: Long,
        title: String,
        body: String,
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pending = createAlarmPendingIntent(context, id, title, body)
        alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
    }

    private fun createAlarmPendingIntent(
        context: Context,
        id: Int,
        title: String,
        body: String,
    ): PendingIntent {
        val intent = Intent(context, AlertNotificationReceiver::class.java).apply {
            putExtra("id", id)
            putExtra("title", title)
            putExtra("body", body)
        }
        return PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
