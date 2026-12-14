package `in`.ac.vnit.collegebuddy.college_buddy

import android.app.PendingIntent
import androidx.core.app.NotificationCompat
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    private var alerts: MethodChannel? = null
    private val alertId = "college_buddy.inbox_id"
    private val CHANNEL = "college_buddy/install_apk"
    private val REQUEST_INSTALL_PERMISSION = 1001

    private var pendingFilePath: String? = null
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(android.app.NotificationManager::class.java)
            val channel = android.app.NotificationChannel(
                "reviews",
                "Campus notifications",
                android.app.NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "New messages from your College Buddy inbox."
                enableVibration(true)
                enableLights(true)
            }
            manager.createNotificationChannel(channel)
        }

        alerts = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "college_buddy/inbox")
        alerts?.setMethodCallHandler { call, result ->
            when (call.method) {
                "sdkInt" -> result.success(Build.VERSION.SDK_INT)
                "initialTap" -> {
                    result.success(intent.getStringExtra(alertId))
                    intent.removeExtra(alertId)
                }
                "show" -> {
                    val id = call.argument<String>("id")
                    if (id != null) {
                        showAlert(id, call.argument<String>("title"), call.argument<String>("body"))
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "installApk") {
                    val path = call.argument<String>("path")!!
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                        !packageManager.canRequestPackageInstalls()
                    ) {
                        // Store state — we'll resume after the user returns from Settings
                        pendingFilePath = path
                        pendingResult = result
                        // Open the "Install unknown apps" Settings page for this app
                        val intent = Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName")
                        )
                        startActivityForResult(intent, REQUEST_INSTALL_PERMISSION)
                    } else {
                        launchInstaller(path, result)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.getStringExtra(alertId)?.let { alerts?.invokeMethod("tap", it) }
    }

    // FCM displays background messages automatically. Foreground messages need a notification.
    private fun showAlert(id: String, title: String?, body: String?) {
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                android.content.pm.PackageManager.PERMISSION_GRANTED
        ) return
        val open = Intent(this, MainActivity::class.java)
            .setAction("college_buddy.inbox.$id")
            .putExtra(alertId, id)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val tap = PendingIntent.getActivity(this, 0, open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notification = NotificationCompat.Builder(this, "reviews")
            .setSmallIcon(R.drawable.ic_campus_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setContentIntent(tap)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .build()
        getSystemService(android.app.NotificationManager::class.java).notify(id, 0, notification)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_INSTALL_PERMISSION) {
            val path = pendingFilePath
            val result = pendingResult
            pendingFilePath = null
            pendingResult = null
            if (path != null && result != null) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                    packageManager.canRequestPackageInstalls()
                ) {
                    launchInstaller(path, result)
                } else {
                    result.error(
                        "PERMISSION_DENIED",
                        "Install unknown apps permission was not granted.",
                        null
                    )
                }
            }
        }
    }

    private fun launchInstaller(filePath: String, result: MethodChannel.Result) {
        try {
            val file = File(filePath)
            val uri = FileProvider.getUriForFile(
                this,
                "${packageName}.fileprovider",
                file
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            result.success(null)
        } catch (e: Exception) {
            result.error("INSTALL_FAILED", e.message, null)
        }
    }
}
