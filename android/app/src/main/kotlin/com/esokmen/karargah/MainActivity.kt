package com.esokmen.karargah

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Başka uygulamalardan paylaşılan içeriği ("Paylaş › Karargâh") ve ana ekrandaki
 * widget'lardan gelen istekleri Flutter tarafına iletir; widget verisini saklar.
 */
class MainActivity : FlutterFragmentActivity() {
    private var channel: MethodChannel? = null
    private var pending: Map<String, Any?>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        SpellChannel.register(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        pending = parse(intent)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "karargah/paylas").also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "ilk" -> {
                        result.success(pending)
                        pending = null
                    }
                    "widgetGuncelle" -> {
                        (call.arguments as? String)?.let { KarargahWidgets.save(this, it) }
                        result.success(null)
                    }
                    "widgetBekleyenler" -> result.success(KarargahWidgets.takePending(this))
                    "kayitBasladi" -> {
                        try { KayitServisi.start(this) } catch (e: Exception) {}
                        result.success(null)
                    }
                    "kayitBitti" -> {
                        try { KayitServisi.stop(this) } catch (e: Exception) {}
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val data = parse(intent) ?: return
        channel?.invokeMethod("yeni", data)
    }

    private fun parse(intent: Intent?): Map<String, Any?>? {
        if (intent == null) return null
        return when (intent.action) {
            ACTION_NEW_NOTE -> mapOf("tur" to "yeniNot")
            KarargahWidgets.ACTION_QUICK -> mapOf("tur" to "hizli")
            KarargahWidgets.ACTION_PHOTO -> mapOf("tur" to "foto")
            KarargahWidgets.ACTION_SCAN -> mapOf("tur" to "tara")
            KarargahWidgets.ACTION_OPEN -> mapOf("tur" to "ac", "not" to intent.getStringExtra("not"))
            Intent.ACTION_SEND, Intent.ACTION_SEND_MULTIPLE -> {
                val uris = mutableListOf<Uri>()
                if (intent.action == Intent.ACTION_SEND) {
                    streamOf(intent)?.let { uris.add(it) }
                } else {
                    uris.addAll(streamsOf(intent))
                }
                mapOf(
                    "tur" to "paylas",
                    "metin" to (intent.getStringExtra(Intent.EXTRA_TEXT) ?: ""),
                    "konu" to (intent.getStringExtra(Intent.EXTRA_SUBJECT) ?: ""),
                    "dosyalar" to uris.mapNotNull { copyToCache(it) },
                )
            }
            else -> null
        }
    }

    @Suppress("DEPRECATION")
    private fun streamOf(intent: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        else intent.getParcelableExtra(Intent.EXTRA_STREAM)

    @Suppress("DEPRECATION")
    private fun streamsOf(intent: Intent): List<Uri> =
        (if (Build.VERSION.SDK_INT >= 33) intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
        else intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM)) ?: emptyList()

    /** Paylaşılan dosyayı uygulamanın geçici klasörüne kopyalar. */
    private fun copyToCache(uri: Uri): Map<String, String>? {
        return try {
            var name = "dosya"
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) c.getString(0)?.let { name = it }
            }
            val safe = name.replace(Regex("[\\\\/:*?\"<>|]"), "_")
            val dir = File(cacheDir, "paylasilan/${System.nanoTime()}").apply { mkdirs() }
            val out = File(dir, safe)
            contentResolver.openInputStream(uri)?.use { input ->
                out.outputStream().use { input.copyTo(it) }
            } ?: return null
            mapOf("yol" to out.absolutePath, "ad" to name)
        } catch (e: Exception) {
            null
        }
    }

    companion object {
        const val ACTION_NEW_NOTE = "com.esokmen.karargah.YENI_NOT"
    }
}
