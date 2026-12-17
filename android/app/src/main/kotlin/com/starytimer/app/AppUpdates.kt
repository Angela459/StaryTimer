package com.starytimer.app

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.Executor

/** Only the APK in the private update directory can reach the system installer. */
@Suppress("DEPRECATION")
internal class AppUpdates(
    private val activity: Activity,
    private val worker: Executor,
) : MethodChannel.MethodCallHandler {
    private var pending: MethodChannel.Result? = null
    private val apk get() = File(activity.cacheDir, "stary-updates/StaryTimer.apk")
    private val packages get() = activity.packageManager
    private val signatureFlags get() = if (Build.VERSION.SDK_INT >= 28)
        PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "version" -> result.success(packages.getPackageInfo(activity.packageName, 0).versionName)
                "openReleases" -> {
                    activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(RELEASE_PAGE)))
                    result.success(null)
                }
                "prepare" -> {
                    if (pending != null) {
                        result.error("busy", "请先完成安装授权。", null)
                    } else if (canInstall()) {
                        result.success(downloadPath())
                    } else {
                        activity.startActivityForResult(
                            Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:" + activity.packageName)),
                            INSTALL_PERMISSION,
                        )
                        pending = result
                    }
                }
                "install" -> {
                    val hash = call.argument<String>("sha256").orEmpty()
                    val version = call.argument<String>("version").orEmpty()
                    verifyAndInstall(hash, version, result)
                }
                else -> result.notImplemented()
            }
        } catch (_: Exception) {
            result.error("update", "无法打开系统服务，请在发布页手动更新。", null)
        }
    }

    private fun canInstall() = Build.VERSION.SDK_INT < 26 || packages.canRequestPackageInstalls()

    fun onPermissionResult(requestCode: Int): Boolean {
        if (requestCode != INSTALL_PERMISSION) return false
        val callback = pending ?: return true
        pending = null
        try {
            callback.success(if (canInstall()) downloadPath() else null)
        } catch (_: Exception) {
            callback.error("storage", "无法准备更新，请检查可用空间。", null)
        }
        return true
    }

    private fun downloadPath(): String {
        val file = apk
        file.parentFile?.mkdirs()
        return file.absolutePath
    }

    private fun signers(info: PackageInfo) =
        if (Build.VERSION.SDK_INT >= 28) info.signingInfo?.apkContentsSigners?.toSet().orEmpty()
        else info.signatures?.toSet().orEmpty()

    private fun versionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()

    private fun verify(file: File, expectedHash: String, version: String) {
        val hash = MessageDigest.getInstance("SHA-256")
        file.inputStream().buffered().use { input ->
            val buffer = ByteArray(65536)
            while (true) {
                val n = input.read(buffer)
                if (n < 0) break
                hash.update(buffer, 0, n)
            }
        }
        val actual = hash.digest().joinToString("") { "%02x".format(it) }
        require(expectedHash == actual) { "安装包校验失败，请重新下载。" }
        val current = packages.getPackageInfo(activity.packageName, signatureFlags)
        val next = packages.getPackageArchiveInfo(file.path, signatureFlags)
        require(next != null && next.packageName == current.packageName &&
            next.versionName == version && versionCode(next) > versionCode(current)) {
            "安装包与应用或目标版本不匹配，已停止更新。"
        }
        val installed = signers(current)
        require(installed.isNotEmpty() && installed == signers(next)) {
            "安装包签名与当前应用不一致，无法覆盖安装。"
        }
    }

    private fun verifyAndInstall(hash: String, version: String, result: MethodChannel.Result) {
        val file = apk
        worker.execute {
            val error = try {
                verify(file, hash, version)
                null
            } catch (e: IllegalArgumentException) {
                e.message ?: "安装包校验失败。"
            } catch (_: Exception) {
                "无法校验安装包，请重新下载。"
            }
            activity.runOnUiThread {
                if (error != null) {
                    result.error("verification", error, null)
                } else if (activity.isFinishing || activity.isDestroyed || !activity.hasWindowFocus()) {
                    result.error("background", "请在前台更新应用。", null)
                } else {
                    try {
                        val uri = FileProvider.getUriForFile(activity, activity.packageName + ".updates", file)
                        val installer = Intent(Intent.ACTION_VIEW)
                            .setDataAndType(uri, "application/vnd.android.package-archive")
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        activity.startActivity(installer)
                        result.success(null)
                    } catch (_: Exception) {
                        result.error("installation", "无法打开系统安装程序，请从发布页更新。", null)
                    }
                }
            }
        }
    }

    private companion object {
        const val INSTALL_PERMISSION = 732
        const val RELEASE_PAGE = "https://github.com/Angela459/StaryTimer/releases/latest"
    }
}
