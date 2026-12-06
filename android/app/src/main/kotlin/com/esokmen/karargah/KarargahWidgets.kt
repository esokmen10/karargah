package com.esokmen.karargah

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject

/**
 * Ana ekran widget'larının ortak parçaları. Flutter tarafı (HomeWidgets) tema
 * renklerini, bugünün görevlerini ve sabit notu JSON olarak buraya yazar.
 */
object KarargahWidgets {
    private const val PREFS = "karargah_widget"
    private const val KEY_DATA = "veri"
    private const val KEY_PENDING = "bekleyen"

    const val ACTION_QUICK = "com.esokmen.karargah.HIZLI"
    const val ACTION_PHOTO = "com.esokmen.karargah.FOTO"
    const val ACTION_SCAN = "com.esokmen.karargah.TARA"
    const val ACTION_OPEN = "com.esokmen.karargah.AC"
    const val ACTION_TOGGLE = "com.esokmen.karargah.GOREV_ISARETLE"

    private val providers = listOf(
        SimgeWidget::class.java,
        HizliNotWidget::class.java,
        IslemlerWidget::class.java,
        GorevlerWidget::class.java,
        SabitNotWidget::class.java,
    )

    fun save(context: Context, json: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY_DATA, json).apply()
        updateAll(context)
    }

    fun data(context: Context): JSONObject? = try {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_DATA, null)?.let { JSONObject(it) }
    } catch (e: Exception) {
        null
    }

    /** Widget'ta işaretlenen görevler ("notId|görevId"); okununca silinir. */
    fun takePending(context: Context): List<String> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val list = prefs.getStringSet(KEY_PENDING, emptySet())?.toList() ?: emptyList()
        prefs.edit().remove(KEY_PENDING).apply()
        return list
    }

    /** Görevi işaretlenmiş say: bekleyenlere ekle ve widget'tan hemen kaldır. */
    fun markDone(context: Context, noteId: String, taskId: String) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val set = (prefs.getStringSet(KEY_PENDING, emptySet()) ?: emptySet()).toMutableSet()
        set.add("$noteId|$taskId")
        val d = data(context)
        if (d != null) {
            val old = d.optJSONArray("gorevler") ?: JSONArray()
            val keep = JSONArray()
            for (i in 0 until old.length()) {
                val t = old.optJSONObject(i) ?: continue
                if (t.optString("not") == noteId && t.optString("gorev") == taskId) continue
                keep.put(t)
            }
            d.put("gorevler", keep)
            prefs.edit().putString(KEY_DATA, d.toString()).putStringSet(KEY_PENDING, set).apply()
        } else {
            prefs.edit().putStringSet(KEY_PENDING, set).apply()
        }
        updateAll(context)
    }

    fun updateAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        for (cls in providers) {
            val ids = manager.getAppWidgetIds(ComponentName(context, cls))
            if (ids.isEmpty()) continue
            val intent = Intent(context, cls).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            }
            context.sendBroadcast(intent)
        }
    }

    // ── Renkler ve yazılar ──
    fun color(d: JSONObject?, key: String, fallback: Long): Int =
        (d?.optJSONObject("renk")?.optLong(key, fallback) ?: fallback).toInt()

    fun accent(d: JSONObject?) = color(d, "vurgu", 0xFF0F6B5C)
    fun onAccent(d: JSONObject?) = color(d, "vurguYazi", 0xFFFFFFFF)
    fun surface(d: JSONObject?) = color(d, "zemin", 0xFFFFFFFF)
    fun text(d: JSONObject?) = color(d, "yazi", 0xFF1C1C1A)
    fun muted(d: JSONObject?) = color(d, "soluk", 0xFF8A8A85)

    fun label(context: Context, d: JSONObject?, key: String, fallbackRes: Int): String =
        d?.optJSONObject("yazi")?.optString(key)?.takeIf { it.isNotEmpty() } ?: context.getString(fallbackRes)

    /** Yuvarlak köşeli zemini temanın rengine boyar. */
    fun paintBackground(views: RemoteViews, color: Int) {
        views.setInt(R.id.w_bg, "setColorFilter", color)
        views.setInt(R.id.w_bg, "setImageAlpha", (color ushr 24) and 0xFF)
    }

    fun activity(context: Context, action: String?, code: Int, noteId: String? = null): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            if (action != null) this.action = action
            if (noteId != null) {
                putExtra("not", noteId)
                data = Uri.parse("karargah://not/$noteId")
            }
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        return PendingIntent.getActivity(
            context, code, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun show(views: RemoteViews, id: Int, visible: Boolean) =
        views.setViewVisibility(id, if (visible) View.VISIBLE else View.GONE)
}

/** Ortak: veriyi okuyup her widget kopyasını çizer. */
abstract class KarargahWidget : AppWidgetProvider() {
    abstract fun build(context: Context, data: JSONObject?): RemoteViews

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val d = KarargahWidgets.data(context)
        for (id in ids) manager.updateAppWidget(id, build(context, d))
    }
}

/** 1×1 yuvarlak simge: dokununca yeni not. */
class SimgeWidget : KarargahWidget() {
    override fun build(context: Context, data: JSONObject?): RemoteViews =
        RemoteViews(context.packageName, R.layout.widget_simge).apply {
            KarargahWidgets.paintBackground(this, KarargahWidgets.accent(data))
            setTextColor(R.id.w_icon, KarargahWidgets.onAccent(data))
            setOnClickPendingIntent(R.id.w_root, KarargahWidgets.activity(context, MainActivity.ACTION_NEW_NOTE, 10))
        }
}

/** 2×1 "Yeni not" düğmesi. */
class HizliNotWidget : KarargahWidget() {
    override fun build(context: Context, data: JSONObject?): RemoteViews =
        RemoteViews(context.packageName, R.layout.hizli_not_widget).apply {
            KarargahWidgets.paintBackground(this, KarargahWidgets.accent(data))
            val fg = KarargahWidgets.onAccent(data)
            setTextColor(R.id.w_icon, fg)
            setTextColor(R.id.w_text, fg)
            setTextViewText(R.id.w_text, KarargahWidgets.label(context, data, "yeni", R.string.hizli_not))
            setOnClickPendingIntent(R.id.w_root, KarargahWidgets.activity(context, MainActivity.ACTION_NEW_NOTE, 0))
        }
}

/** 4×1 hızlı işlemler: Not · Hızlı · Fotoğraf · Tara. */
class IslemlerWidget : KarargahWidget() {
    override fun build(context: Context, data: JSONObject?): RemoteViews =
        RemoteViews(context.packageName, R.layout.widget_islemler).apply {
            KarargahWidgets.paintBackground(this, KarargahWidgets.accent(data))
            val fg = KarargahWidgets.onAccent(data)
            val cells = listOf(
                Triple(R.id.w_a1, R.id.w_l1, "not" to R.string.w_not),
                Triple(R.id.w_a2, R.id.w_l2, "hizli" to R.string.w_hizli),
                Triple(R.id.w_a3, R.id.w_l3, "foto" to R.string.w_foto),
                Triple(R.id.w_a4, R.id.w_l4, "tara" to R.string.w_tara),
            )
            for ((_, labelId, key) in cells) {
                setTextViewText(labelId, KarargahWidgets.label(context, data, key.first, key.second))
                setTextColor(labelId, fg)
            }
            for (id in listOf(R.id.w_i1, R.id.w_i2, R.id.w_i3, R.id.w_i4)) setTextColor(id, fg)
            setOnClickPendingIntent(R.id.w_a1, KarargahWidgets.activity(context, MainActivity.ACTION_NEW_NOTE, 20))
            setOnClickPendingIntent(R.id.w_a2, KarargahWidgets.activity(context, KarargahWidgets.ACTION_QUICK, 21))
            setOnClickPendingIntent(R.id.w_a3, KarargahWidgets.activity(context, KarargahWidgets.ACTION_PHOTO, 22))
            setOnClickPendingIntent(R.id.w_a4, KarargahWidgets.activity(context, KarargahWidgets.ACTION_SCAN, 23))
        }
}

/** Bugünün (ve gecikmiş) görevleri; kutuya dokununca tamamlanır. */
class GorevlerWidget : KarargahWidget() {
    private val rows = listOf(
        Triple(R.id.g_r1, R.id.g_k1, R.id.g_t1),
        Triple(R.id.g_r2, R.id.g_k2, R.id.g_t2),
        Triple(R.id.g_r3, R.id.g_k3, R.id.g_t3),
        Triple(R.id.g_r4, R.id.g_k4, R.id.g_t4),
        Triple(R.id.g_r5, R.id.g_k5, R.id.g_t5),
    )

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == KarargahWidgets.ACTION_TOGGLE) {
            val note = intent.getStringExtra("not")
            val task = intent.getStringExtra("gorev")
            if (note != null && task != null) KarargahWidgets.markDone(context, note, task)
            return
        }
        super.onReceive(context, intent)
    }

    override fun build(context: Context, data: JSONObject?): RemoteViews =
        RemoteViews(context.packageName, R.layout.widget_gorevler).apply {
            KarargahWidgets.paintBackground(this, KarargahWidgets.surface(data))
            val text = KarargahWidgets.text(data)
            val muted = KarargahWidgets.muted(data)
            val accent = KarargahWidgets.accent(data)
            setTextViewText(R.id.g_title, KarargahWidgets.label(context, data, "bugun", R.string.w_bugun))
            setTextColor(R.id.g_title, text)
            setTextColor(R.id.g_add, accent)
            setOnClickPendingIntent(R.id.g_title, KarargahWidgets.activity(context, null, 30))
            setOnClickPendingIntent(R.id.g_add, KarargahWidgets.activity(context, MainActivity.ACTION_NEW_NOTE, 31))
            val tasks = data?.optJSONArray("gorevler") ?: JSONArray()
            for ((i, row) in rows.withIndex()) {
                val (rowId, boxId, textId) = row
                val t = tasks.optJSONObject(i)
                KarargahWidgets.show(this, rowId, t != null)
                if (t == null) continue
                val noteId = t.optString("not")
                val taskId = t.optString("gorev")
                val late = t.optBoolean("gecikti")
                setTextViewText(textId, t.optString("metin"))
                setTextColor(textId, if (late) 0xFFB3261E.toInt() else text)
                setTextColor(boxId, if (late) 0xFFB3261E.toInt() else accent)
                val toggle = Intent(context, GorevlerWidget::class.java).apply {
                    action = KarargahWidgets.ACTION_TOGGLE
                    putExtra("not", noteId)
                    putExtra("gorev", taskId)
                    setData(Uri.parse("karargah://gorev/$noteId/$taskId"))
                }
                setOnClickPendingIntent(
                    boxId,
                    android.app.PendingIntent.getBroadcast(
                        context, 100 + i, toggle,
                        android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE,
                    ),
                )
                setOnClickPendingIntent(textId, KarargahWidgets.activity(context, KarargahWidgets.ACTION_OPEN, 200 + i, noteId))
            }
            val empty = tasks.length() == 0
            KarargahWidgets.show(this, R.id.g_empty, empty)
            setTextViewText(R.id.g_empty, KarargahWidgets.label(context, data, "bos", R.string.w_bos))
            setTextColor(R.id.g_empty, muted)
            val more = data?.optInt("fazla", 0) ?: 0
            KarargahWidgets.show(this, R.id.g_more, more > 0)
            setTextViewText(R.id.g_more, "+$more ${KarargahWidgets.label(context, data, "fazla", R.string.w_fazla)}")
            setTextColor(R.id.g_more, muted)
        }
}

/** Seçilen bir notu ana ekranda gösterir. */
class SabitNotWidget : KarargahWidget() {
    override fun build(context: Context, data: JSONObject?): RemoteViews =
        RemoteViews(context.packageName, R.layout.widget_sabit).apply {
            KarargahWidgets.paintBackground(this, KarargahWidgets.surface(data))
            val note = data?.optJSONObject("sabit")
            setTextColor(R.id.s_title, KarargahWidgets.text(data))
            setTextColor(R.id.s_body, KarargahWidgets.muted(data))
            if (note == null) {
                setTextViewText(R.id.s_title, "📌")
                setTextViewText(R.id.s_body, KarargahWidgets.label(context, data, "sabitYok", R.string.w_sabit_yok))
                setOnClickPendingIntent(R.id.w_root, KarargahWidgets.activity(context, null, 40))
            } else {
                setTextViewText(R.id.s_title, "📌 " + note.optString("baslik"))
                setTextViewText(R.id.s_body, note.optString("metin"))
                setOnClickPendingIntent(
                    R.id.w_root,
                    KarargahWidgets.activity(context, KarargahWidgets.ACTION_OPEN, 41, note.optString("id")),
                )
            }
        }
}
