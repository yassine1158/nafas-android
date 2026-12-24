package com.nafas.app

import java.io.File
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * The widget shows what the app shows: test/fixtures/widget_vectors.json holds cards the app wrote and, for a time
 * after each, the days, words and money the app gives then, and amounts of money as the app writes them
 * (test/widget_card_test.dart writes and checks it).
 */
class WidgetTextTest {
    private val vectors = JSONObject(File("../../test/fixtures/widget_vectors.json").readText())
    private val cards = vectors.getJSONArray("cards")

    @Test
    fun everyVectorShowsWhatTheAppShows() {
        assertTrue(cards.length() > 300)
        for (i in 0 until cards.length()) {
            val case = cards.getJSONObject(i)
            val card = case.getJSONObject("card")
            val shown = WidgetText.shown(card, case.getLong("now"))
            val want = listOf("number", "label", "money", "starts", "empty").map {
                if (case.isNull(it)) null else case.getString(it)
            }
            assertEquals("case $i", want, listOf(shown.number, shown.label, shown.money, shown.starts, shown.empty))
            assertEquals("case $i", if (card.has("empty")) null else card.getString("sos"), shown.sos)
        }
    }

    @Test
    fun moneyIsWrittenAsTheAppWritesIt() {
        val money = vectors.getJSONArray("money")
        assertEquals(150, money.length())
        for (i in 0 until money.length()) {
            val case = money.getJSONObject(i)
            val written = WidgetText.money(case.getDouble("amount"), case.getJSONObject("pattern"))
            assertEquals("money $i", case.getString("text"), written)
        }
    }

    @Test
    fun beforeTheAppWroteACardItShowsNothingOfItsOwn() {
        assertEquals(Shown(null, null, null, null, null, null), WidgetText.shown(null, 1799613000000))
    }
}
