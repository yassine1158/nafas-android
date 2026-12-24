package com.nafas.app

import android.content.Context
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon

/** The shortcuts of the app's icon (a long press on it): "I want to smoke" and "Today's promise". */
object IconShortcuts {
    private val icons = mapOf("sos" to R.drawable.ic_shortcut_sos, "pledge" to R.drawable.ic_shortcut_pledge)

    /** Shows [items], each a page ("sos" or "pledge") and its words in the app's language, in that order; [] none. */
    fun set(context: Context, items: List<Pair<String, String>>) {
        val shortcuts = items.filter { it.first in icons }.mapIndexed { rank, (page, words) ->
            ShortcutInfo.Builder(context, page)
                .setShortLabel(words)
                .setLongLabel(words)
                .setIcon(Icon.createWithResource(context, icons.getValue(page)))
                .setIntent(Launch.intent(context, page))
                .setRank(rank)
                .build()
        }
        // Refused when changed too often while the app is in the background: the app tries again at its next sync.
        check(context.getSystemService(ShortcutManager::class.java).setDynamicShortcuts(shortcuts)) { "rate limited" }
    }
}
