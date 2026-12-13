package io.github.krolbot.vospool

import android.content.Intent
import android.provider.Settings
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File
import java.security.MessageDigest

@RunWith(AndroidJUnit4::class)
class AppUpdaterTest {
    private val context = ApplicationProvider.getApplicationContext<android.content.Context>()
    private lateinit var updater: AppUpdater
    private lateinit var fixture: File

    @Before
    fun setUp() {
        updater = AppUpdater(context)
        context.getSharedPreferences("vo_spool_updater", android.content.Context.MODE_PRIVATE).edit().clear().commit()
        fixture = File(requireNotNull(context.getExternalFilesDir("updates")), "VO-Spool-999.0.0.apk")
        fixture.parentFile?.mkdirs()
        File(context.applicationInfo.sourceDir).copyTo(fixture, overwrite = true)
    }

    @After
    fun tearDown() {
        context.getSharedPreferences("vo_spool_updater", android.content.Context.MODE_PRIVATE).edit().clear().commit()
        fixture.delete()
    }

    @Test
    fun archiveWithMismatchedNativeVersionIsRejected() {
        val installed = context.packageManager.getPackageInfo(context.packageName, 0)
        val release = release(versionCode = installed.longVersionCode + 1)

        assertFalse(updater.validate(release))
    }

    @Test
    fun archiveWithWrongDigestIsRejected() {
        val installed = context.packageManager.getPackageInfo(context.packageName, 0)
        val release = release(versionCode = installed.longVersionCode + 1).copy(sha256 = "0".repeat(64))

        assertFalse(updater.validate(release))
    }

    @Test
    fun installerIntentUsesReadOnlyUpdaterUri() {
        val intent = updater.installerIntent(release(versionCode = 1))

        assertEquals(Intent.ACTION_VIEW, intent.action)
        assertEquals("content", intent.data?.scheme)
        assertEquals("${context.packageName}.updateprovider", intent.data?.authority)
        assertEquals("application/vnd.android.package-archive", intent.type)
        assertTrue(intent.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION != 0)
    }

    @Test
    fun permissionIntentTargetsThisPackage() {
        val intent = updater.permissionIntent()

        assertEquals(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, intent.action)
        assertEquals("package", intent.data?.scheme)
        assertEquals(context.packageName, intent.data?.schemeSpecificPart)
    }

    @Test
    fun installedTargetIsRemovedDuringStatusRestore() {
        val installed = context.packageManager.getPackageInfo(context.packageName, 0)
        val release = release(versionCode = installed.longVersionCode)
        context.getSharedPreferences("vo_spool_updater", android.content.Context.MODE_PRIVATE)
            .edit()
            .putLong("downloadId", 1L)
            .putString("version", release.version)
            .putLong("versionCode", release.versionCode)
            .putLong("size", release.size)
            .putString("sha256", release.sha256)
            .putString("url", release.url)
            .putString("notes", release.notes)
            .commit()

        assertEquals("idle", updater.status()["phase"])
        assertFalse(fixture.exists())
        assertFalse(context.getSharedPreferences("vo_spool_updater", android.content.Context.MODE_PRIVATE).contains("downloadId"))
    }

    private fun release(versionCode: Long): AppUpdater.Release = AppUpdater.Release(
        version = "999.0.0",
        versionCode = versionCode,
        size = fixture.length(),
        sha256 = sha256(fixture),
        url = "https://github.com/krolbot/Valve-Oil-Spool/releases/download/v999.0.0/VO-Spool-999.0.0.apk",
        notes = "fixture",
    )

    private fun sha256(file: File): String = MessageDigest.getInstance("SHA-256").let { digest ->
        file.inputStream().use { input ->
            val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
            while (true) {
                val read = input.read(buffer)
                if (read < 0) break
                digest.update(buffer, 0, read)
            }
        }
        digest.digest().joinToString("") { "%02x".format(it.toInt() and 0xff) }
    }
}
