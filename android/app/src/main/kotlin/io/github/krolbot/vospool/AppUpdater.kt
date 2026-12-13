package io.github.krolbot.vospool

import android.app.Activity
import android.app.DownloadManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Base64
import androidx.core.content.FileProvider
import java.io.File
import java.io.FileInputStream
import java.security.MessageDigest
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

internal class AppUpdater(context: Context) {
    private val context = context.applicationContext
    private val downloads = this.context.getSystemService(DownloadManager::class.java)
    private val preferences = this.context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
    private val mainHandler = Handler(Looper.getMainLooper())
    private var verifiedDownloadId: Long? = null
    private var verifiedResult = false

    fun status(callback: (Map<String, Any?>) -> Unit) = execute(callback) {
        callback(status())
    }

    fun download(release: Release, callback: (Map<String, Any?>) -> Unit) = execute(callback) {
        if (!release.isTrusted() || release.versionCode <= installedVersionCode()) {
            callback(snapshot("error", release, error = ERROR_UNAVAILABLE))
            return@execute
        }
        val directory = updatesDirectory()
        if (directory == null || (!directory.exists() && !directory.mkdirs())) {
            callback(snapshot("error", release, error = ERROR_STORAGE))
            return@execute
        }
        discardOwnedDownload(readRelease())
        var downloadId = NO_DOWNLOAD
        try {
            val request = DownloadManager.Request(Uri.parse(release.url))
                .setTitle("VO Spool ${release.version}")
                .setDestinationInExternalFilesDir(context, UPDATES_DIRECTORY, release.fileName)
            downloadId = downloads.enqueue(request)
            if (!preferences.edit().putLong(KEY_DOWNLOAD_ID, downloadId).applyRelease(release).commit()) {
                downloads.remove(downloadId)
                callback(snapshot("error", release, error = ERROR_STORAGE))
                return@execute
            }
            verifiedDownloadId = null
            callback(snapshot("waiting", release, bytes = 0))
        } catch (_: SecurityException) {
            if (downloadId != NO_DOWNLOAD) downloads.remove(downloadId)
            callback(snapshot("error", release, error = ERROR_STORAGE))
        } catch (_: Exception) {
            if (downloadId != NO_DOWNLOAD) downloads.remove(downloadId)
            callback(snapshot("error", release, error = ERROR_DOWNLOAD_FAILED))
        }
    }

    fun cancel(callback: (Map<String, Any?>) -> Unit) = execute(callback) {
        discardOwnedDownload(readRelease())
        callback(snapshot("idle"))
    }

    fun install(activity: Activity, callback: (Map<String, Any?>) -> Unit) = execute(callback) {
        val release = readRelease()
        if (release == null) {
            callback(snapshot("error", error = ERROR_UNAVAILABLE))
            return@execute
        }
        if (!validate(release)) {
            discardOwnedDownload(release)
            callback(snapshot("error", release, error = ERROR_INVALID_APK))
            return@execute
        }
        mainHandler.post {
            callback(if (canRequestInstalls()) launchInstaller(activity, release) else launchPermissionSettings(activity, release))
        }
    }

    fun permission(activity: Activity, callback: (Map<String, Any?>) -> Unit) = execute(callback) {
        val current = status()
        if (current["phase"] != "ready" && current["phase"] != "permission") {
            callback(current)
            return@execute
        }
        val release = readRelease() ?: run {
            callback(snapshot("error", error = ERROR_UNAVAILABLE))
            return@execute
        }
        mainHandler.post {
            callback(if (canRequestInstalls()) snapshot("ready", release, bytes = release.size) else launchPermissionSettings(activity, release))
        }
    }

    internal fun status(): Map<String, Any?> {
        val release = readRelease()
        if (release == null) {
            if (preferences.contains(KEY_DOWNLOAD_ID)) discardOwnedDownload(null)
            return snapshot("idle")
        }
        if (installedVersionCode() >= release.versionCode) {
            discardOwnedDownload(release)
            return snapshot("idle")
        }
        val downloadId = preferences.getLong(KEY_DOWNLOAD_ID, NO_DOWNLOAD)
        if (downloadId == NO_DOWNLOAD) {
            discardOwnedDownload(release)
            return snapshot("error", release, error = ERROR_DOWNLOAD_FAILED)
        }
        val cursor = downloads.query(DownloadManager.Query().setFilterById(downloadId)) ?: run {
            discardOwnedDownload(release)
            return snapshot("error", release, error = ERROR_DOWNLOAD_FAILED)
        }
        cursor.use {
            if (!it.moveToFirst()) {
                discardOwnedDownload(release)
                return snapshot("error", release, error = ERROR_DOWNLOAD_FAILED)
            }
            val bytes = it.getLong(it.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR))
            return when (it.getInt(it.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS))) {
                DownloadManager.STATUS_SUCCESSFUL -> {
                    if (verifiedDownloadId != downloadId) {
                        verifiedDownloadId = downloadId
                        verifiedResult = validate(release)
                    }
                    if (verifiedResult) {
                        snapshot(if (canRequestInstalls()) "ready" else "permission", release, bytes = release.size)
                    } else {
                        discardOwnedDownload(release)
                        snapshot("error", release, error = ERROR_INVALID_APK)
                    }
                }
                DownloadManager.STATUS_PENDING, DownloadManager.STATUS_PAUSED -> snapshot("waiting", release, bytes = bytes)
                DownloadManager.STATUS_RUNNING -> snapshot("downloading", release, bytes = bytes)
                else -> {
                    discardOwnedDownload(release)
                    snapshot("error", release, error = ERROR_DOWNLOAD_FAILED)
                }
            }
        }
    }

    internal fun validate(release: Release): Boolean {
        val file = releaseFile(release) ?: return false
        if (!file.isFile || file.length() != release.size || sha256(file) != release.sha256) return false
        val archive = archiveInfo(file) ?: return false
        if (archive.packageName != context.packageName || versionCode(archive) != release.versionCode || archive.versionName != release.version) return false
        if (release.versionCode <= installedVersionCode()) return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && (archive.applicationInfo?.minSdkVersion ?: return false) > Build.VERSION.SDK_INT) return false
        val installed = installedPackageInfo() ?: return false
        return signerSet(archive).isNotEmpty() && signerSet(archive) == signerSet(installed)
    }

    internal fun installerIntent(release: Release): Intent {
        val file = requireNotNull(releaseFile(release))
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.updateprovider", file)
        return Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }

    private fun launchInstaller(activity: Activity, release: Release): Map<String, Any?> {
        if (activity.isFinishing || activity.isDestroyed) return snapshot("error", release, error = ERROR_INSTALLER)
        return try {
            activity.startActivity(installerIntent(release))
            snapshot("ready", release, bytes = release.size)
        } catch (_: Exception) {
            snapshot("error", release, error = ERROR_INSTALLER)
        }
    }

    private fun launchPermissionSettings(activity: Activity, release: Release): Map<String, Any?> {
        if (activity.isFinishing || activity.isDestroyed) return snapshot("error", release, error = ERROR_INSTALLER)
        return try {
            activity.startActivity(permissionIntent())
            snapshot("permission", release, bytes = release.size)
        } catch (_: Exception) {
            snapshot("error", release, error = ERROR_INSTALLER)
        }
    }

    private fun canRequestInstalls(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O || context.packageManager.canRequestPackageInstalls()

    internal fun permissionIntent(): Intent =
        Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${context.packageName}"))

    private fun execute(callback: (Map<String, Any?>) -> Unit, action: () -> Unit) {
        executor.execute {
            try { action() }
            catch (_: Exception) { callback(snapshot("error", error = ERROR_UNAVAILABLE)) }
        }
    }

    private fun discardOwnedDownload(release: Release?) {
        val downloadId = preferences.getLong(KEY_DOWNLOAD_ID, NO_DOWNLOAD)
        if (downloadId != NO_DOWNLOAD) downloads.remove(downloadId)
        releaseFile(release)?.delete()
        preferences.edit().clear().apply()
        verifiedDownloadId = null
        verifiedResult = false
    }

    private fun readRelease(): Release? {
        val version = preferences.getString(KEY_VERSION, null) ?: return null
        val versionCode = preferences.getLong(KEY_VERSION_CODE, NO_DOWNLOAD)
        val size = preferences.getLong(KEY_SIZE, NO_DOWNLOAD)
        val sha256 = preferences.getString(KEY_SHA256, null) ?: return null
        val url = preferences.getString(KEY_URL, null) ?: return null
        val notes = preferences.getString(KEY_NOTES, null) ?: return null
        return Release(version, versionCode, size, sha256, url, notes).takeIf { it.isTrusted() }
    }

    private fun updatesDirectory(): File? = context.getExternalFilesDir(UPDATES_DIRECTORY)

    private fun releaseFile(release: Release?): File? =
        release?.let { updatesDirectory()?.let { directory -> File(directory, it.fileName) } }

    private fun installedVersionCode(): Long = installedPackageInfo()?.let(::versionCode) ?: Long.MAX_VALUE

    private fun installedPackageInfo(): PackageInfo? = try {
        packageInfo(context.packageName)
    } catch (_: PackageManager.NameNotFoundException) {
        null
    }

    private fun archiveInfo(file: File): PackageInfo? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        context.packageManager.getPackageArchiveInfo(
            file.absolutePath,
            PackageManager.PackageInfoFlags.of(PackageManager.GET_SIGNING_CERTIFICATES.toLong()),
        )
    } else {
        @Suppress("DEPRECATION")
        context.packageManager.getPackageArchiveInfo(file.absolutePath, signatureFlags())
    }

    private fun packageInfo(packageName: String): PackageInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        context.packageManager.getPackageInfo(
            packageName,
            PackageManager.PackageInfoFlags.of(PackageManager.GET_SIGNING_CERTIFICATES.toLong()),
        )
    } else {
        @Suppress("DEPRECATION")
        context.packageManager.getPackageInfo(packageName, signatureFlags())
    }

    @Suppress("DEPRECATION")
    private fun signatureFlags(): Int = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P)
        PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES

    private fun versionCode(info: PackageInfo): Long = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
        info.longVersionCode
    } else {
        @Suppress("DEPRECATION")
        info.versionCode.toLong()
    }

    private fun signerSet(info: PackageInfo): Set<String> {
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners
        } else {
            @Suppress("DEPRECATION")
            info.signatures
        } ?: return emptySet()
        return signatures.map { Base64.encodeToString(it.toByteArray(), Base64.NO_WRAP) }.toSet()
    }

    private fun sha256(file: File): String = MessageDigest.getInstance("SHA-256").let { digest ->
        FileInputStream(file).use { input ->
            val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
            while (true) {
                val read = input.read(buffer)
                if (read < 0) break
                digest.update(buffer, 0, read)
            }
        }
        digest.digest().joinToString("") { "%02x".format(it.toInt() and 0xff) }
    }

    private fun snapshot(
        phase: String,
        release: Release? = null,
        bytes: Long? = null,
        error: String? = null,
    ): Map<String, Any?> = buildMap {
        put("phase", phase)
        if (bytes != null) put("bytes", bytes)
        if (release != null) put("release", release.toMap())
        if (error != null) put("error", error)
    }

    internal data class Release(
        val version: String,
        val versionCode: Long,
        val size: Long,
        val sha256: String,
        val url: String,
        val notes: String,
    ) {
        val fileName get() = "VO-Spool-$version.apk"

        fun isTrusted(): Boolean =
            VERSION.matches(version) && versionCode in 1..2100000000L && size in 1..536870912L && notes.length <= 20000 && SHA256.matches(sha256) &&
                url == "https://github.com/krolbot/Valve-Oil-Spool/releases/download/v$version/$fileName"

        fun toMap(): Map<String, Any> = mapOf(
            "version" to version,
            "versionCode" to versionCode,
            "size" to size,
            "sha256" to sha256,
            "url" to url,
            "notes" to notes,
        )
    }

    private fun SharedPreferences.Editor.applyRelease(release: Release): SharedPreferences.Editor =
        putString(KEY_VERSION, release.version)
            .putLong(KEY_VERSION_CODE, release.versionCode)
            .putLong(KEY_SIZE, release.size)
            .putString(KEY_SHA256, release.sha256)
            .putString(KEY_URL, release.url)
            .putString(KEY_NOTES, release.notes)

    companion object {
        private val executor: ExecutorService = Executors.newSingleThreadExecutor()
        private const val PREFERENCES = "vo_spool_updater"
        private const val UPDATES_DIRECTORY = "updates"
        private const val KEY_DOWNLOAD_ID = "downloadId"
        private const val KEY_VERSION = "version"
        private const val KEY_VERSION_CODE = "versionCode"
        private const val KEY_SIZE = "size"
        private const val KEY_SHA256 = "sha256"
        private const val KEY_URL = "url"
        private const val KEY_NOTES = "notes"
        private const val NO_DOWNLOAD = -1L
        private const val ERROR_DOWNLOAD_FAILED = "download_failed"
        private const val ERROR_INVALID_APK = "invalid_apk"
        private const val ERROR_STORAGE = "storage"
        private const val ERROR_INSTALLER = "installer"
        private const val ERROR_UNAVAILABLE = "unavailable"
        private val VERSION = Regex("^\\d+\\.\\d+\\.\\d+$")
        private val SHA256 = Regex("^[0-9a-f]{64}$")
    }
}
