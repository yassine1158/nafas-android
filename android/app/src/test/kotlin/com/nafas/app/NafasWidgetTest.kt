package com.nafas.app

import org.junit.Assert.assertEquals
import org.junit.Test

/** Before Android 12 the widget gives the phone one layout for each orientation: the money line where it fits. */
class NafasWidgetTest {
    @Test
    fun aPortraitWidgetWithRoomShowsTheMoneyBeforeAndroid12() {
        // A 2 x 2 on a phone: 212 dp high in portrait, 100 dp in landscape.
        assertEquals("landscape, portrait", Pair(false, true), NafasWidget.tallByOrientation(100, 212))
        assertEquals("landscape, portrait", Pair(true, true), NafasWidget.tallByOrientation(150, 300))
        assertEquals("landscape, portrait", Pair(false, false), NafasWidget.tallByOrientation(90, 149))
    }
}
