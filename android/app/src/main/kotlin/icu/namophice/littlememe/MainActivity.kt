package icu.namophice.littlememe

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * MethodChannel 宿主：驱动常驻通知前台服务（FR-UX24 / FR-UX25 / D-UX22）。
 *
 * - `sync(enabled)`：Android 13+ 未授通知权限时先申请；拒绝 → 返回 false，
 *   UI 回退开关并提示（可再次开启并引导到系统设置）。
 * - `isActive()`：系统侧通知是否常驻。
 */
class MainActivity : FlutterActivity() {

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingSyncEnabled = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "sync" -> handleSync(call.arguments as? Boolean ?: false, result)
                "isActive" -> result.success(OngoingNotificationService.isActive(this))
                else -> result.notImplemented()
            }
        }
    }

    private fun handleSync(enabled: Boolean, result: MethodChannel.Result) {
        if (!enabled) {
            stopService(Intent(this, OngoingNotificationService::class.java))
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            pendingPermissionResult = result
            pendingSyncEnabled = enabled
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                REQUEST_POST_NOTIFICATIONS,
            )
            return
        }
        result.success(startOngoingNotification())
    }

    private fun startOngoingNotification(): Boolean {
        return try {
            val intent = Intent(this, OngoingNotificationService::class.java)
            ContextCompat.startForegroundService(this, intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_POST_NOTIFICATIONS) {
            return
        }
        val result = pendingPermissionResult ?: return
        val enabled = pendingSyncEnabled
        pendingPermissionResult = null
        pendingSyncEnabled = false
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted && enabled) {
            result.success(startOngoingNotification())
        } else {
            // 拒绝：开关回退为关闭并提示（FR-UX25）；系统设置入口由 UI 引导。
            result.success(false)
        }
    }

    /** 打开本应用的通知设置页（拒绝后的引导入口）。 */
    fun openNotificationSettings() {
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
            putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        }
        startActivity(intent)
    }

    companion object {
        const val CHANNEL_NAME = "icu.namophice.littlememe/ongoing_notification"
        const val REQUEST_POST_NOTIFICATIONS = 1001
    }
}
