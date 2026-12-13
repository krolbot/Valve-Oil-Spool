package io.github.krolbot.vospool

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val updater by lazy { AppUpdater(applicationContext) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATES_CHANNEL)
            .setMethodCallHandler { call, result -> handleUpdateCall(call, result) }
    }

    private fun handleUpdateCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> updater.status { reply(result, it) }
            "download" -> {
                val release = releaseFrom(call.arguments)
                if (release == null) {
                    result.success(mapOf("phase" to "error", "error" to "unavailable"))
                } else {
                    updater.download(release) { reply(result, it) }
                }
            }
            "cancel" -> updater.cancel { reply(result, it) }
            "install" -> updater.install(this) { reply(result, it) }
            "permission" -> updater.permission(this) { reply(result, it) }
            else -> result.notImplemented()
        }
    }

    private fun reply(result: MethodChannel.Result, snapshot: Map<String, Any?>) {
        runOnUiThread { result.success(snapshot) }
    }

    private fun releaseFrom(arguments: Any?): AppUpdater.Release? {
        val values = arguments as? Map<*, *> ?: return null
        val version = values["version"] as? String ?: return null
        val versionCode = (values["versionCode"] as? Number)?.toLong() ?: return null
        val size = (values["size"] as? Number)?.toLong() ?: return null
        val sha256 = values["sha256"] as? String ?: return null
        val url = values["url"] as? String ?: return null
        val notes = values["notes"] as? String ?: return null
        return AppUpdater.Release(version, versionCode, size, sha256, url, notes).takeIf { it.isTrusted() }
    }

    private companion object {
        const val UPDATES_CHANNEL = "io.github.krolbot.vospool/updates"
    }
}
