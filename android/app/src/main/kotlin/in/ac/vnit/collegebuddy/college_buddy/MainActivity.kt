package `in`.ac.vnit.collegebuddy.college_buddy

import android.app.PendingIntent
import android.content.ContentValues
import android.content.Intent
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    private var alerts: MethodChannel? = null
    private val alertId = "college_buddy.inbox_id"
    private val CHANNEL = "college_buddy/install_apk"
    private val MEDIA_DOWNLOAD_CHANNEL = "college_buddy/media_download"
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
                when (call.method) {
                    "getBaseVersionCode" -> result.success(BuildConfig.BASE_VERSION_CODE)
                    "getPrimaryAbi" -> {
                        val abi = Build.SUPPORTED_ABIS.firstOrNull { supported ->
                            supported == "arm64-v8a" ||
                                supported == "armeabi-v7a" ||
                                supported == "x86_64"
                        } ?: "universal"
                        result.success(abi)
                    }
                    "installApk" -> {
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
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MEDIA_DOWNLOAD_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "saveToDevice") {
                    val tempPath = call.argument<String>("tempPath")
                    val fileName = call.argument<String>("fileName")
                    val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                    if (tempPath.isNullOrEmpty() || fileName.isNullOrEmpty()) {
                        result.error("INVALID_ARGS", "Missing file path or name.", null)
                        return@setMethodCallHandler
                    }
                    Thread {
                        try {
                            val savedLabel = saveFileToDevice(tempPath, fileName, mimeType)
                            runOnUiThread { result.success(savedLabel) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("SAVE_FAILED", e.message, null) }
                        }
                    }.start()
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

    private fun saveFileToDevice(tempPath: String, fileName: String, mimeType: String): String {
        val sourceFile = File(tempPath)
        if (!sourceFile.exists()) {
            throw IllegalStateException("Downloaded temp file does not exist.")
        }

        val (publicSubDir, relativeFolder, label) = when {
            mimeType.startsWith("image/") -> Triple(
                Environment.DIRECTORY_PICTURES,
                "${Environment.DIRECTORY_PICTURES}/CollegeBuddy",
                "Pictures/CollegeBuddy"
            )
            mimeType.startsWith("video/") -> Triple(
                Environment.DIRECTORY_MOVIES,
                "${Environment.DIRECTORY_MOVIES}/CollegeBuddy",
                "Movies/CollegeBuddy"
            )
            else -> Triple(
                Environment.DIRECTORY_DOWNLOADS,
                "${Environment.DIRECTORY_DOWNLOADS}/CollegeBuddy",
                "Downloads/CollegeBuddy"
            )
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val collection = when {
                mimeType.startsWith("image/") -> MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                mimeType.startsWith("video/") -> MediaStore.Video.Media.EXTERNAL_CONTENT_URI
                else -> MediaStore.Downloads.EXTERNAL_CONTENT_URI
            }
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                put(MediaStore.MediaColumns.RELATIVE_PATH, relativeFolder)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = contentResolver.insert(collection, values)
                ?: throw IllegalStateException("Could not create MediaStore entry.")
            try {
                contentResolver.openOutputStream(uri)?.use { out ->
                    sourceFile.inputStream().use { input -> input.copyTo(out) }
                } ?: throw IllegalStateException("Could not open output stream.")
                val doneValues = ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                contentResolver.update(uri, doneValues, null, null)
                return "$label/$fileName"
            } catch (e: Exception) {
                contentResolver.delete(uri, null, null)
                throw e
            }
        }

        @Suppress("DEPRECATION")
        val publicRoot = Environment.getExternalStoragePublicDirectory(publicSubDir)
        val canWritePublic = Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(android.Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
            android.content.pm.PackageManager.PERMISSION_GRANTED
        val targetDir = if (canWritePublic && publicRoot != null) {
            File(publicRoot, "CollegeBuddy")
        } else {
            File(getExternalFilesDir(publicSubDir) ?: filesDir, "CollegeBuddy")
        }
        if (!targetDir.exists()) targetDir.mkdirs()

        val destFile = uniqueTargetFile(targetDir, fileName)
        sourceFile.inputStream().use { input ->
            destFile.outputStream().use { out -> input.copyTo(out) }
        }
        MediaScannerConnection.scanFile(
            this,
            arrayOf(destFile.absolutePath),
            arrayOf(mimeType),
            null
        )
        return if (canWritePublic) "$label/${destFile.name}" else destFile.absolutePath
    }

    private fun uniqueTargetFile(dir: File, fileName: String): File {
        var candidate = File(dir, fileName)
        if (!candidate.exists()) return candidate
        val dot = fileName.lastIndexOf('.')
        val stem = if (dot > 0) fileName.substring(0, dot) else fileName
        val ext = if (dot > 0) fileName.substring(dot) else ""
        var index = 1
        while (candidate.exists()) {
            candidate = File(dir, "$stem ($index)$ext")
            index++
        }
        return candidate
    }
}
