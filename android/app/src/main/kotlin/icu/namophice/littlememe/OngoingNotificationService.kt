package icu.namophice.littlememe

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
import androidx.core.app.NotificationCompat

/**
 * 常驻通知前台服务（FR-UX24 / D-UX22）：只作「进入程序」的常驻入口，
 * 不承载导入任务（导入仍不做前台服务，import.md Q-I04 其余口径不变）。
 *
 * - 通知 ongoing（不可划掉），点按 = 打开 / 前置主窗；
 * - START_STICKY：被划掉后系统清理 → 服务与通知自动重建；
 * - 本服务无网络 / 定位能力；前台服务类型按 D-UX28 分流：
 *   Android 16+（API 36）用 longRunning，Android 14/15（API 34/35）用 specialUse。
 */
class OngoingNotificationService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "Little Meme"
        val text = intent?.getStringExtra(EXTRA_TEXT) ?: ""
        startForegroundCompat(title, text)
        // 被划掉 / 系统回收后由系统重新拉起（START_STICKY 语义）。
        return START_STICKY
    }

    private fun startForegroundCompat(title: String, text: String) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = CHANNEL_DESCRIPTION
                setShowBadge(false)
            }
            manager.createNotificationChannel(channel)
        }
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification: Notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(text)
            .setSmallIcon(R.drawable.ic_notification_mono)
            .setOngoing(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setContentIntent(pendingIntent)
            .build()
        // D-UX28：Android 16（API 36）用 longRunning；Android 14/15（API 34/35）
        // 用 specialUse（需 manifest 的 PROPERTY_SPECIAL_USE_FGS_SUBTYPE 说明用途）；
        // 更低版本无需声明前台服务类型。
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_LONG_RUNNING,
            )
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    companion object {
        const val CHANNEL_ID = "little_meme_ongoing"
        const val CHANNEL_NAME = "Little Meme"
        const val CHANNEL_DESCRIPTION = "常驻通知栏入口"
        const val NOTIFICATION_ID = 4101
        const val EXTRA_TITLE = "title"
        const val EXTRA_TEXT = "text"

        /** 系统侧是否已在常驻（通知存在即视为活跃）。 */
        fun isActive(context: Context): Boolean {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            return manager.activeNotifications.any { it.id == NOTIFICATION_ID }
        }
    }
}
