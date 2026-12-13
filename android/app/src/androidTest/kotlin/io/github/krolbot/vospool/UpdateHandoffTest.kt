package io.github.krolbot.vospool

import android.app.DownloadManager
import android.content.Context
import org.json.JSONObject
import androidx.test.core.app.ActivityScenario
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

@RunWith(AndroidJUnit4::class)
class UpdateHandoffTest {
    private val context = ApplicationProvider.getApplicationContext<Context>()
    private val prefs get() = context.getSharedPreferences("vo_spool_updater", Context.MODE_PRIVATE)
    private val candidate get() = File(context.getExternalFilesDir("fixtures"), "candidate.apk")
    private val marker get() = File(context.filesDir, "updater-preserved-record.json")

    private fun release(file: File = candidate): AppUpdater.Release {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(8192)
            while (true) { val n = input.read(buffer); if (n < 0) break; digest.update(buffer, 0, n) }
        }
        return AppUpdater.Release("0.3.4", 11, file.length(),
            digest.digest().joinToString("") { "%02x".format(it.toInt() and 255) },
            "https://github.com/krolbot/Valve-Oil-Spool/releases/download/v0.3.4/VO-Spool-0.3.4.apk", "CI fixture")
    }

    @Suppress("DEPRECATION")
    private fun stage(): AppUpdater.Release {
        AppUpdater(context).cancel { }
        // All updater operations share the serial executor; wait before staging files.
        await { callback -> AppUpdater(context).status(callback) }
        val target = release()
        val file = File(context.getExternalFilesDir("updates"), target.fileName)
        file.parentFile!!.mkdirs(); candidate.copyTo(file, overwrite = true)
        val manager = context.getSystemService(DownloadManager::class.java)
        val id = manager.addCompletedDownload("VO Spool test", "Update test", false,
            "application/vnd.android.package-archive", file.absolutePath, file.length(), true)
        assertTrue(prefs.edit().putLong("downloadId", id)
            .putString("version", target.version).putLong("versionCode", target.versionCode)
            .putLong("size", target.size).putString("sha256", target.sha256)
            .putString("url", target.url).putString("notes", target.notes).commit())
        return target
    }

    private fun await(action: ((Map<String, Any?>) -> Unit) -> Unit): Map<String, Any?> {
        val latch = CountDownLatch(1); var value: Map<String, Any?>? = null
        action { value = it; latch.countDown() }
        assertTrue("Updater callback timed out", latch.await(30, TimeUnit.SECONDS))
        return requireNotNull(value)
    }

    @Test
    fun validatedDownloadRestoresAndCancellationRemovesOnlyUpdaterFiles() {
        val target = stage()
        val updater = AppUpdater(context)
        val file = File(context.getExternalFilesDir("updates"), target.fileName)
        assertTrue("Staged APK must exist", file.isFile)
        assertEquals("Staged APK size", target.size, file.length())
        assertEquals("Staged APK digest", target.sha256, release(file).sha256)
        val flags = android.content.pm.PackageManager.GET_SIGNING_CERTIFICATES
        val archive = requireNotNull(context.packageManager.getPackageArchiveInfo(file.absolutePath, flags))
        val installed = context.packageManager.getPackageInfo(context.packageName, flags)
        assertEquals("Candidate package", context.packageName, archive.packageName)
        assertEquals("Candidate version", target.version, archive.versionName)
        assertEquals("Candidate native version", target.versionCode, archive.longVersionCode)
        assertEquals("Installed native version", 10L, installed.longVersionCode)
        assertTrue("Candidate minimum SDK", requireNotNull(archive.applicationInfo).minSdkVersion <= android.os.Build.VERSION.SDK_INT)
        assertEquals("Candidate signer", installed.signingInfo!!.apkContentsSigners.toSet(), archive.signingInfo!!.apkContentsSigners.toSet())
        assertTrue("Complete native validation", updater.validate(target))
        assertTrue(AppUpdater(context).status()["phase"] in setOf("ready", "permission"))
        marker.writeText("{\"record\":\"keep-me\"}")
        assertEquals("idle", await(updater::cancel)["phase"])
        assertFalse(File(context.getExternalFilesDir("updates"), target.fileName).exists())
        assertEquals("{\"record\":\"keep-me\"}", marker.readText())
    }

    @Test
    fun tamperedArchiveIsRejectedAgainAtInstallTime() {
        val target = stage(); val updater = AppUpdater(context)
        assertTrue(updater.validate(target))
        File(context.getExternalFilesDir("updates"), target.fileName).appendText("tampered")
        ActivityScenario.launch(MainActivity::class.java).use { scenario ->
            val result = await { callback -> scenario.onActivity { updater.install(it, callback) } }
            assertTrue(result["error"] in setOf("invalid_apk", "unavailable"))
            assertFalse(updater.validate(target))
        }
    }

    @Test
    fun foreignPackageIsRejectedDespiteMatchingSizeAndDigest() {
        val foreign = File(InstrumentationRegistry.getInstrumentation().context.applicationInfo.sourceDir)
        val target = release(foreign)
        val file = File(context.getExternalFilesDir("updates"), target.fileName)
        foreign.copyTo(file, overwrite = true)
        assertFalse(AppUpdater(context).validate(target))
        file.delete()
    }

    @Test
    fun foreignSignerIsRejectedDespiteMatchingIdentityAndDigest() {
        val foreign = File(context.getExternalFilesDir("fixtures"), "wrong-signer.apk")
        val target = release(foreign)
        val file = File(context.getExternalFilesDir("updates"), target.fileName)
        foreign.copyTo(file, overwrite = true)
        assertFalse(AppUpdater(context).validate(target))
        file.delete()
    }

    @Test
    fun startRealDownload() {
        val data = JSONObject(File(context.getExternalFilesDir("fixtures"), "published.json").readText())
        val target = AppUpdater.Release(data.getString("version"), 11, data.getLong("size"),
            data.getString("sha256"),
            "https://github.com/krolbot/Valve-Oil-Spool/releases/download/v${data.getString("version")}/VO-Spool-${data.getString("version")}.apk", "Download test")
        assertEquals("waiting", await { AppUpdater(context).download(target, it) }["phase"])
        assertTrue(prefs.getLong("downloadId", -1) > 0)
    }

    @Test
    fun cancelRestoredRealDownload() {
        val id = prefs.getLong("downloadId", -1)
        assertTrue(id > 0)
        assertEquals("idle", await(AppUpdater(context)::cancel)["phase"])
        context.getSystemService(DownloadManager::class.java).query(DownloadManager.Query().setFilterById(id)).use {
            assertFalse(it.moveToFirst())
        }
        assertFalse(prefs.contains("downloadId"))
    }

    @Test
    fun downloadedOlderReleaseIsRejectedAfterProcessRestart() {
        assertTrue(prefs.getLong("downloadId", -1) > 0)
        val updater = AppUpdater(context)
        val deadline = System.nanoTime() + TimeUnit.MINUTES.toNanos(3)
        while (System.nanoTime() < deadline) {
            val state = await(updater::status)
            if (state["phase"] == "error") {
                // The genuine public APK has an older native version and a release signer,
                // whereas this isolated test install is debug-signed. Never hand it off.
                assertEquals("invalid_apk", state["error"])
                return
            }
            assertTrue(state["phase"] in setOf("waiting", "downloading"))
            Thread.sleep(250)
        }
        fail("DownloadManager did not complete the real public APK download")
    }

    @Test
    fun openPermissionSettings() {
        stage()
        assertEquals("permission", AppUpdater(context).status()["phase"])
        val scenario = ActivityScenario.launch(MainActivity::class.java)
        val updater = AppUpdater(context)
        val result = await { callback -> scenario.onActivity { updater.permission(it, callback) } }
        assertEquals("permission", result["phase"])
    }

    @Test
    fun deniedPermissionRemainsRetryable() {
        assertEquals("permission", AppUpdater(context).status()["phase"])
    }

    @Test
    fun openVerifiedInstaller() {
        stage()
        marker.writeText("{\"record\":\"keep-me\"}")
        val updater = AppUpdater(context)
        assertEquals("ready", updater.status()["phase"])
        val scenario = ActivityScenario.launch(MainActivity::class.java)
        val result = await { callback -> scenario.onActivity { updater.install(it, callback) } }
        assertEquals("ready", result["phase"])
        // The external CI driver confirms the system prompt after instrumentation exits.
    }

    @Test
    fun verifyAfterUpdate() {
        assertEquals(11L, context.packageManager.getPackageInfo(context.packageName, 0).longVersionCode)
        assertEquals("{\"record\":\"keep-me\"}", marker.readText())
        assertEquals("idle", AppUpdater(context).status()["phase"])
        assertFalse(prefs.contains("downloadId"))
    }
}
