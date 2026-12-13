package io.github.krolbot.vospool

import android.app.PendingIntent
import android.content.Intent
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.os.Handler
import android.os.Looper
import im.nfc.flutter_nfc_kit.FlutterNfcKitPlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val updater by lazy { AppUpdater(applicationContext) }
    private var discoveredTag: Tag? = null
    private var discoveryComplete = false
    private var polling = false
    private var resumed = false
    private var discoveryEnabled = false

    private fun enableDiscovery() {
        if (!resumed || polling || !discoveryEnabled) return
        val adapter = NfcAdapter.getDefaultAdapter(this) ?: return
        val intent = Intent(this, javaClass).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val pending = PendingIntent.getActivity(
            this, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        )
        adapter.enableForegroundDispatch(this, pending, null, null)
    }

    private fun completeTag(tag: Tag) {
        discoveredTag = tag
        discoveryComplete = false
        val adapter = NfcAdapter.getDefaultAdapter(this)
        val ignored = adapter?.ignore(tag, 500, {
            if (discoveredTag === tag) {
                discoveredTag = null
                discoveryComplete = false
            }
        }, Handler(Looper.getMainLooper())) ?: false
        if (ignored) {
            discoveryComplete = true
        } else if (discoveredTag === tag) {
            discoveredTag = null
        }
    }

    override fun onResume() {
        super.onResume()
        resumed = true
        enableDiscovery()
    }

    override fun onPause() {
        resumed = false
        if (!polling) NfcAdapter.getDefaultAdapter(this)?.disableForegroundDispatch(this)
        super.onPause()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val tag = intent.getParcelableExtra<Tag>(NfcAdapter.EXTRA_TAG) ?: return
        val active = discoveredTag
        if (!discoveryEnabled || polling || (active != null &&
            (!discoveryComplete || tag.id.contentEquals(active.id)))) return
        discoveredTag = tag
        discoveryComplete = false
        FlutterNfcKitPlugin.handleTag(tag)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATES_CHANNEL)
            .setMethodCallHandler { call, result -> handleUpdateCall(call, result) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NFC_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setDiscoveryEnabled" -> {
                        val enabled = call.arguments as? Boolean
                        if (enabled == null) {
                            result.error("invalid_argument", "Expected a boolean", null)
                        } else {
                            discoveryEnabled = enabled
                            if (enabled) {
                                enableDiscovery()
                            } else if (resumed && !polling) {
                                NfcAdapter.getDefaultAdapter(this)?.disableForegroundDispatch(this)
                            }
                            result.success(null)
                        }
                    }
                    "completeDiscovery" -> {
                        if (!polling) discoveredTag?.let(::completeTag)
                        result.success(null)
                    }
                    "beginPoll" -> {
                        if (resumed) NfcAdapter.getDefaultAdapter(this)?.disableForegroundDispatch(this)
                        polling = true
                        result.success(null)
                    }
                    "endPoll" -> {
                        (FlutterNfcKitPlugin.takePolledTag() ?: discoveredTag)?.let(::completeTag)
                        polling = false
                        enableDiscovery()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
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
        const val NFC_CHANNEL = "io.github.krolbot.vospool/nfc"
    }
}
