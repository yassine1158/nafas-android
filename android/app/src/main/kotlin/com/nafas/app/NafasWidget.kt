package com.nafas.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject

/**
 * The home screen widget (res/layout/nafas_widget.xml): drawn from the card the app gave last, each hour
 * (res/xml/nafas_widget_info.xml), at each new card and when it is resized.
 */
class NafasWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = draw(context, manager, ids)

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) =
        draw(context, manager, intArrayOf(id))

    companion object {
        private const val PREFS = "nafas.widget"
        private const val CARD = "card"

        /** From this height (dp) on, the money line shows too. */
        private const val TALL = 150f

        /** Keeps [card], the JSON the app wrote (lib/data/widget_card.dart), and draws each placed widget from it. */
        fun save(context: Context, card: String) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(CARD, card).apply()
            val manager = AppWidgetManager.getInstance(context)
            draw(context, manager, manager.getAppWidgetIds(ComponentName(context, NafasWidget::class.java)))
        }

        private fun draw(context: Context, manager: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val shown = shown(context)
            for (id in ids) {
                val views = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    // The launcher takes the largest that fits.
                    RemoteViews(mapOf(SizeF(110f, 110f) to views(context, shown, tall = false),
                        SizeF(110f, TALL) to views(context, shown, tall = true)))
                } else {
                    val options = manager.getAppWidgetOptions(id)
                    val (landscape, portrait) = tallByOrientation(
                        options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT),
                        options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT))
                    RemoteViews(views(context, shown, landscape), views(context, shown, portrait))
                }
                manager.updateAppWidget(id, views)
            }
        }

        /**
         * Before Android 12, whether the widget is tall enough for the money line in landscape and in portrait
         * (RemoteViews(landscape, portrait)): a launcher draws it at its least height in landscape and at its
         * greatest height in portrait, the heights (dp) the widget's options give.
         */
        fun tallByOrientation(minHeight: Int, maxHeight: Int): Pair<Boolean, Boolean> =
            Pair(minHeight >= TALL, maxHeight >= TALL)

        /** What to show now; a card it cannot read counts as none. */
        private fun shown(context: Context): Shown {
            val now = System.currentTimeMillis()
            val text = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(CARD, null)
            return try {
                WidgetText.shown(text?.let { JSONObject(it) }, now)
            } catch (e: Exception) {
                Log.w("NafasWidget", "card not read", e)
                WidgetText.shown(null, now)
            }
        }

        private fun views(context: Context, shown: Shown, tall: Boolean): RemoteViews {
            val v = RemoteViews(context.packageName, R.layout.nafas_widget)
            fun show(id: Int, text: String?) {
                v.setTextViewText(id, text ?: "")
                v.setViewVisibility(id, if (text == null) View.GONE else View.VISIBLE)
            }
            show(R.id.number, shown.number)
            show(R.id.label, shown.label)
            show(R.id.money, shown.money?.takeIf { tall })
            show(R.id.note, if (shown.number != null) null
                else shown.starts ?: shown.empty ?: context.getString(R.string.widget_open))
            show(R.id.sos, shown.sos)
            v.setOnClickPendingIntent(android.R.id.background, open(context, 1, "home"))
            v.setOnClickPendingIntent(R.id.sos, open(context, 2, "sos"))
            return v
        }

        private fun open(context: Context, code: Int, page: String): PendingIntent =
            PendingIntent.getActivity(context, code, Launch.intent(context, page),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }
}
