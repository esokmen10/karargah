package com.esokmen.karargah

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.view.textservice.SentenceSuggestionsInfo
import android.view.textservice.SpellCheckerSession
import android.view.textservice.SuggestionsInfo
import android.view.textservice.TextInfo
import android.view.textservice.TextServicesManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/** Karargâh yazım denetimi: telefonun (klavyenin) yazım denetleyicisi. */
object SpellChannel {
    fun register(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "karargah/yazim").setMethodCallHandler { call, result ->
            val lang = call.argument<String>("dil") ?: "tr"
            when (call.method) {
                "destek" -> result.success(session(context, lang, null) != null)
                "denetle" -> {
                    val text = call.argument<String>("metin") ?: ""
                    check(context, lang, text) { ranges, _ -> result.success(ranges) }
                }
                "oner" -> {
                    val word = call.argument<String>("kelime") ?: ""
                    check(context, lang, word) { _, suggestions -> result.success(suggestions.firstOrNull() ?: emptyList<String>()) }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun session(context: Context, lang: String, listener: SpellCheckerSession.SpellCheckerSessionListener?): SpellCheckerSession? {
        val tsm = context.getSystemService(Context.TEXT_SERVICES_MANAGER_SERVICE) as? TextServicesManager ?: return null
        val l = listener ?: object : SpellCheckerSession.SpellCheckerSessionListener {
            override fun onGetSuggestions(results: Array<out SuggestionsInfo>?) {}
            override fun onGetSentenceSuggestions(results: Array<out SentenceSuggestionsInfo>?) {}
        }
        val s = tsm.newSpellCheckerSession(null, Locale(lang), l, false)
        if (listener == null) s?.close()
        return s
    }

    /** Metni satır satır denetler; yanlış kelimelerin (başlangıç, uzunluk) listesini ve önerilerini verir. */
    private fun check(context: Context, lang: String, text: String, done: (List<Int>, List<List<String>>) -> Unit) {
        val main = Handler(Looper.getMainLooper())
        var finished = false
        fun finish(r: List<Int>, s: List<List<String>>) {
            if (finished) return
            finished = true
            main.post { done(r, s) }
        }
        // Satırlar ve metindeki konumları (boş satırlar atlanır).
        val lines = mutableListOf<Pair<Int, String>>()
        var pos = 0
        for (line in text.split('\n')) {
            if (line.isNotBlank()) lines.add(pos to line)
            pos += line.length + 1
        }
        if (lines.isEmpty()) return finish(emptyList(), emptyList())
        var holder: SpellCheckerSession? = null
        val listener = object : SpellCheckerSession.SpellCheckerSessionListener {
            override fun onGetSuggestions(results: Array<out SuggestionsInfo>?) {}
            override fun onGetSentenceSuggestions(results: Array<out SentenceSuggestionsInfo>?) {
                val ranges = mutableListOf<Int>()
                val suggestions = mutableListOf<List<String>>()
                results?.forEachIndexed { idx, info ->
                    if (info == null || idx >= lines.size) return@forEachIndexed
                    val base = lines[idx].first
                    for (i in 0 until info.suggestionsCount) {
                        val s = info.getSuggestionsInfoAt(i)
                        val typo = (s.suggestionsAttributes and SuggestionsInfo.RESULT_ATTR_LOOKS_LIKE_TYPO) != 0
                        if (!typo) continue
                        ranges.add(base + info.getOffsetAt(i))
                        ranges.add(info.getLengthAt(i))
                        suggestions.add((0 until s.suggestionsCount).map { s.getSuggestionAt(it) })
                    }
                }
                holder?.close()
                finish(ranges, suggestions)
            }
        }
        val s = session(context, lang, listener)
        if (s == null) return finish(emptyList(), emptyList())
        holder = s
        s.getSentenceSuggestions(lines.take(200).map { TextInfo(it.second) }.toTypedArray(), 5)
        // Denetleyici cevap vermezse bekletme.
        main.postDelayed({ holder?.close(); finish(emptyList(), emptyList()) }, 4000)
    }
}
