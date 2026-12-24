package com.nafas.app

import android.content.Intent

/** How a start of the app is read: only a new tap may open a page. */
object Launch {
    /**
     * True when the activity starts for a new tap. From Recents (Android marks the intent) or brought back after
     * the system ended the app (the activity comes back with its saved state), it gets again the intent that first
     * opened it: a tap long done.
     */
    fun fresh(flags: Int, restored: Boolean): Boolean =
        !restored && flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0
}
