package com.fouassi.ylicence

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class AlertNotificationReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", 1001)
        val title = intent.getStringExtra("title") ?: return
        val body = intent.getStringExtra("body").orEmpty()
        AlertNotificationHelper.showNotification(context, id, title, body)
    }
}
