package com.nafas.app

import android.content.Intent
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Only a new tap may open a page: an old intent given again must not. */
class LaunchTest {
    @Test
    fun aNewTapIsFresh() {
        assertTrue(Launch.fresh(Intent.FLAG_ACTIVITY_NEW_TASK, restored = false))
    }

    @Test
    fun fromRecentsIsNot() {
        assertFalse(
            Launch.fresh(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY, restored = false)
        )
    }

    @Test
    fun broughtBackAfterTheSystemEndedTheAppIsNot() {
        assertFalse(Launch.fresh(Intent.FLAG_ACTIVITY_NEW_TASK, restored = true))
    }

    @Test
    fun aWidgetOrShortcutAsksForAPage() {
        for (page in listOf("sos", "pledge", "home")) assertEquals(page, Launch.asked("com.nafas.app.OPEN", page))
    }

    @Test
    fun nothingElseOpensAPage() {
        assertNull(Launch.asked(Intent.ACTION_MAIN, "sos"))
        assertNull(Launch.asked(null, "sos"))
        assertNull(Launch.asked("com.nafas.app.OPEN", "settings"))
        assertNull(Launch.asked("com.nafas.app.OPEN", null))
    }
}
