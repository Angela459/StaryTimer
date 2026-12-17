package com.starytimer.app

import android.app.Activity
import android.content.Intent
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors
import java.util.zip.ZipEntry
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream

class MainActivity : FlutterActivity() {
    private val storageWorker = Executors.newSingleThreadExecutor()
    private val updates = AppUpdates(this, storageWorker)
    private var pendingDocument: DocumentRequest? = null

    private data class DocumentRequest(
        val operation: String,
        val result: MethodChannel.Result,
        val entries: Map<String, ByteArray> = emptyMap(),
    )

    @Suppress("DEPRECATION")
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (!hasFocus) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.insetsController?.apply {
                systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                hide(WindowInsets.Type.systemBars())
            }
        } else {
            window.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
                View.SYSTEM_UI_FLAG_FULLSCREEN or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.starytimer.app/updates")
            .setMethodCallHandler(updates)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.starytimer.app/storage")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "storePath" -> result.success(File(filesDir, "stary_timer.json").absolutePath)
                    "pickImage" -> chooseDocument(DocumentRequest(call.method, result), "image/*")
                    "importZip" -> chooseDocument(DocumentRequest(call.method, result), "application/zip")
                    "exportZip" -> {
                        val entries = call.arguments as? Map<*, *>
                        if (entries == null || entries.any { it.key !is String || it.value !is ByteArray }) {
                            result.error("arguments", "无法读取待导出的数据。", null)
                        } else {
                            val files = entries.entries.associate { it.key as String to it.value as ByteArray }
                            chooseDocument(DocumentRequest(call.method, result, files), "application/zip")
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun chooseDocument(request: DocumentRequest, mime: String) {
        if (pendingDocument != null) {
            request.result.error("busy", "请先完成打开的文件选择。", null)
            return
        }
        val exporting = request.operation == "exportZip"
        val intent = Intent(if (exporting) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(mime)
        if (exporting) {
            val stamp = SimpleDateFormat("yyyyMMdd_HHmmss", Locale.ROOT).format(Date())
            intent.putExtra(Intent.EXTRA_TITLE, "StaryTimer_$stamp.zip")
        } else if (request.operation == "importZip") {
            intent.type = "*/*"
            intent.putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/zip", "application/x-zip-compressed", "application/octet-stream"))
        }
        pendingDocument = request
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, DOCUMENT_REQUEST)
        } catch (error: Exception) {
            pendingDocument = null
            request.result.error("picker", error.localizedMessage, null)
        }
    }

    @Deprecated("Activity results are forwarded to the FlutterActivity.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (updates.onPermissionResult(requestCode)) return
        if (requestCode != DOCUMENT_REQUEST) return
        val request = pendingDocument ?: return
        pendingDocument = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            request.result.success(null)
            return
        }
        storageWorker.execute {
            try {
                val value = when (request.operation) {
                    "pickImage" -> readImage(uri)
                    "importZip" -> readBackup(uri)
                    else -> writeBackup(uri, request.entries)
                }
                runOnUiThread { request.result.success(value) }
            } catch (error: Exception) {
                runOnUiThread { request.result.error("storage", error.localizedMessage, null) }
            }
        }
    }

    private fun readImage(uri: Uri): ByteArray {
        val output = ByteArrayOutputStream()
        openInput(uri).use { it.copyLimited(MAX_IMAGE_BYTES, output) }
        val bytes = output.toByteArray()
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) throw IOException("无法识别这张图片。")
        return bytes
    }

    private fun readBackup(uri: Uri): Map<String, ByteArray> {
        val entries = linkedMapOf<String, ByteArray>()
        var remaining = MAX_BACKUP_BYTES
        var count = 0
        ZipInputStream(openInput(uri).buffered()).use { zip ->
            while (true) {
                val entry = zip.nextEntry ?: break
                if (++count > 4096) throw IOException("压缩包包含过多文件。")
                val name = entry.name
                val keep = !entry.isDirectory && isBackupEntry(name)
                val output = if (keep) ByteArrayOutputStream() else null
                remaining -= zip.copyLimited(remaining, output)
                if (output != null && entries.put(name, output.toByteArray()) != null) {
                    throw IOException("压缩包包含重复数据文件。")
                }
                zip.closeEntry()
            }
        }
        return entries
    }

    private fun writeBackup(uri: Uri, entries: Map<String, ByteArray>): Boolean {
        val stream = contentResolver.openOutputStream(uri)
            ?: throw IOException("无法打开保存位置。")
        ZipOutputStream(stream.buffered()).use { zip ->
            for ((name, bytes) in entries) {
                if (!isBackupEntry(name)) throw IOException("无效的备份文件名。")
                zip.putNextEntry(ZipEntry(name))
                zip.write(bytes)
                zip.closeEntry()
            }
        }
        return true
    }

    private fun openInput(uri: Uri): InputStream = contentResolver.openInputStream(uri)
        ?: throw IOException("无法打开选择的文件。")

    private fun InputStream.copyLimited(limit: Int, output: OutputStream?): Int {
        val buffer = ByteArray(8192)
        var size = 0
        while (true) {
            val amount = read(buffer)
            if (amount < 0) break
            size += amount
            if (size > limit) throw IOException("文件太大。")
            output?.write(buffer, 0, amount)
        }
        return size
    }

    private fun isBackupEntry(name: String): Boolean =
        name in BACKUP_FILES || SCENE_FILE.matches(name)

    override fun onDestroy() {
        storageWorker.shutdown()
        super.onDestroy()
    }

    private companion object {
        const val DOCUMENT_REQUEST = 731
        const val MAX_IMAGE_BYTES = 16 * 1024 * 1024
        const val MAX_BACKUP_BYTES = 64 * 1024 * 1024
        val SCENE_FILE = Regex("""scene_[^/\\]+\.json""")
        val BACKUP_FILES = setOf("tasks.json", "flutter_settings.json", "avatar.jpg", "background.jpg", "star.png")
    }
}
