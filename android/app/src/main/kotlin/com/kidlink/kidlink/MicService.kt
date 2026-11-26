package com.kidlink.kidlink

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Foreground-сервис с типом microphone. Сам микрофон не использует,
 * им управляет WebRTC во Flutter. Сервис нужен, чтобы Android не убил
 * приложение и чтобы постоянное уведомление было видно ребёнку.
 */
class MicService : Service() {

    companion object {
        const val STATUS_CHANNEL = "kidlink_status"
        const val ALERT_CHANNEL = "kidlink_alert"
        const val STATUS_ID = 1001
        const val ALERT_ID = 2001

        private fun nm(ctx: Context) =
            ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        fun ensureChannels(ctx: Context) {
            if (Build.VERSION.SDK_INT < 26) return
            val m = nm(ctx)
            if (m.getNotificationChannel(STATUS_CHANNEL) == null) {
                m.createNotificationChannel(
                    NotificationChannel(STATUS_CHANNEL, "Статус KidLink", NotificationManager.IMPORTANCE_LOW)
                )
            }
            if (m.getNotificationChannel(ALERT_CHANNEL) == null) {
                m.createNotificationChannel(
                    NotificationChannel(ALERT_CHANNEL, "Запросы на сеанс", NotificationManager.IMPORTANCE_HIGH)
                )
            }
        }

        private fun openAppIntent(ctx: Context, code: Int): PendingIntent {
            val i = Intent(ctx, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            return PendingIntent.getActivity(
                ctx, code, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
        }

        @Suppress("DEPRECATION")
        private fun builder(ctx: Context, channel: String): Notification.Builder =
            if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, channel)
            else Notification.Builder(ctx)

        fun buildStatus(ctx: Context, text: String): Notification {
            ensureChannels(ctx)
            return builder(ctx, STATUS_CHANNEL)
                .setSmallIcon(ctx.applicationInfo.icon)
                .setContentTitle("KidLink")
                .setContentText(text)
                .setOngoing(true)
                .setContentIntent(openAppIntent(ctx, 0))
                .build()
        }

        @Suppress("DEPRECATION")
        fun showAlert(ctx: Context, title: String, text: String) {
            ensureChannels(ctx)
            val b = builder(ctx, ALERT_CHANNEL)
                .setSmallIcon(ctx.applicationInfo.icon)
                .setContentTitle(title)
                .setContentText(text)
                .setAutoCancel(true)
                .setContentIntent(openAppIntent(ctx, 1))
            if (Build.VERSION.SDK_INT < 26) b.setPriority(Notification.PRIORITY_HIGH)
            nm(ctx).notify(ALERT_ID, b.build())
        }

        fun cancelAlert(ctx: Context) = nm(ctx).cancel(ALERT_ID)

        fun updateStatus(ctx: Context, text: String) =
            nm(ctx).notify(STATUS_ID, buildStatus(ctx, text))
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val text = intent?.getStringExtra("text") ?: "Готов к сеансу. Микрофон выключен."
        val n = buildStatus(this, text)
        if (Build.VERSION.SDK_INT >= 30) {
            startForeground(STATUS_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
        } else {
            startForeground(STATUS_ID, n)
        }
        return START_NOT_STICKY
    }
}
