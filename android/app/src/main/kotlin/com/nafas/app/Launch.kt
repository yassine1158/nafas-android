package com.nafas.app

import android.content.Context
import android.content.Intent

/** How a start of the app is read: only a new tap may open a page. */
object Launch {
    /** The action of a tap on the widget or on an icon shortcut; the extra [EXTRA_OPEN] names the page. */
    const val ACTION_OPEN = "com.nafas.app.OPEN"
    const val EXTRA_OPEN = "nafas.open"
    private val pages = setOf("sos", "pledge", "home")

    /**
     * True when the activity starts for a new tap. From Recents (Android marks the intent) or brought back after
     * the system ended the app (the activity comes back with its saved state), it gets again the intent that first
     * opened it: a tap long done.
     */
    fun fresh(flags: Int, restored: Boolean): Boolean =
        !restored && flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0

    /**
     * The intent of a tap on the widget or on an icon shortcut: to the one activity of the app, the activities above
     * it closed (a picture picker, a settings page), so that no second copy of the app opens over the first.
     */
    fun intent(context: Context, page: String): Intent =
        Intent(context, MainActivity::class.java).setAction(ACTION_OPEN).putExtra(EXTRA_OPEN, page).addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)

    /** The page that a tap on the widget or on an icon shortcut asks for: null for any other intent. */
    fun asked(action: String?, page: String?): String? = page?.takeIf { action == ACTION_OPEN && it in pages }
}
