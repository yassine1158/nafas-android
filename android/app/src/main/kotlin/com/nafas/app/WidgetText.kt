package com.nafas.app

import java.math.BigDecimal
import java.math.MathContext
import java.math.RoundingMode
import org.json.JSONObject

/** What the widget shows; each part is null when it does not show. */
data class Shown(
    /** The days smoke-free, written as the app writes them. */
    val number: String?,
    /** The words under the days ("days smoke-free"). */
    val label: String?,
    /** The money saved, in its line ("€46.80 saved"). */
    val money: String?,
    /** Before the quit time, in place of the days: "Starts {date}". */
    val starts: String?,
    /** With no profile yet: "Open Nafas to begin." */
    val empty: String?,
    /** The words of the button that opens SOS ("I want to smoke"). */
    val sos: String?,
)

/**
 * Works out what the widget shows at a time from the card the app wrote (lib/data/widget_card.dart): the days and
 * the money saved as the app counts them (computeStats), written as the app writes them (Formats.fmtInt and
 * MoneyPattern), so that it stays right hour after hour while the app is closed.
 */
object WidgetText {
    private const val DAY = 86_400_000L

    fun shown(card: JSONObject?, now: Long): Shown {
        if (card == null) return Shown(null, null, null, null, null, null)
        if (card.has("empty")) return Shown(null, null, null, null, card.getString("empty"), null)
        val sos = card.getString("sos")
        val start = card.getLong("start")
        if (now < start) return Shown(null, null, null, card.getString("starts"), null, sos)
        val elapsed = now - start
        val days = elapsed / DAY
        val words = card.getJSONArray("words")
        val avoided = maxOf(0.0, elapsed.toDouble() / DAY * card.getDouble("perDay") - card.getInt("slipCigs"))
        return Shown(
            number = number(days.toDouble(), 0, card.getString("grp"), "", card.getInt("minGroup"), trim = true),
            label = words.getString(minOf(days, words.length() - 1L).toInt()),
            money = card.getString("saved").replace("{money}", money(avoided * card.getDouble("perCig"),
                card.getJSONObject("money"))),
            starts = null,
            empty = null,
            sos = sos,
        )
    }

    /** [amount] (not negative) as the app's MoneyPattern [p] writes it. */
    fun money(amount: Double, p: JSONObject): String {
        val n = number(amount, p.getInt("frac"), p.getString("grp"), p.getString("dec"), p.getInt("minGroup"),
            p.getBoolean("trim"))
        val s = p.getString("pre") + n + p.getString("suf")
        // In right-to-left text, kept in one left-to-right piece, without its own direction marks.
        return if (p.getBoolean("iso")) "\u2066" + s.replace(Regex("[\u200e\u200f]"), "") + "\u2069" else s
    }

    /** [v] (not negative) with [frac] decimals, grouped by [grp] from 3 + [minGroup] whole digits on. */
    private fun number(v: Double, frac: Int, grp: String, dec: String, minGroup: Int, trim: Boolean): String {
        if (v.isNaN()) return "NaN"
        if (v.isInfinite()) return "∞"
        val (whole, part) = round(v, frac)
        val f = if (trim) part.trimEnd('0') else part
        val w = if (whole.length >= 3 + minGroup) group(whole, grp) else whole
        return if (f.isEmpty()) w else w + dec + f
    }

    private fun group(digits: String, mark: String): String {
        val out = StringBuilder()
        for (i in digits.indices) {
            if (i > 0 && (digits.length - i) % 3 == 0) out.append(mark)
            out.append(digits[i])
        }
        return out.toString()
    }

    /**
     * [v] (finite, not negative) rounded half up to [frac] decimals, as (whole digits, decimals). Rounds the
     * shortest decimal form of the number, as the app does: 1.005 gives 1.01 although the double closest to 1.005 is
     * a little under it.
     */
    private fun round(v: Double, frac: Int): Pair<String, String> {
        var (digits, point) = shortest(v)
        if (point < 0) {
            digits = "0".repeat(-point) + digits
            point = 0
        }
        val keep = point + frac
        if (digits.length <= keep) digits = digits.padEnd(keep + 1, '0')
        var kept = digits.substring(0, keep)
        if (digits[keep] >= '5') kept = plusOne(kept)
        val wholeLen = kept.length - frac
        val whole = kept.substring(0, wholeLen).replaceFirst(Regex("^0+(?=\\d)"), "")
        return Pair(whole.ifEmpty { "0" }, kept.substring(wholeLen))
    }

    /** The fewest digits that give [v] (finite, not negative) back, and how many come before the decimal point. */
    private fun shortest(v: Double): Pair<String, Int> {
        val exact = BigDecimal(v)
        for (p in 1..17) {
            val r = exact.round(MathContext(p, RoundingMode.HALF_EVEN))
            if (r.toDouble() == v) {
                val digits = r.unscaledValue().abs().toString()
                return Pair(digits, digits.length - r.scale())
            }
        }
        error("17 digits always give a double back")
    }

    private fun plusOne(d: String): String {
        val c = d.toCharArray()
        var i = c.size - 1
        while (i >= 0 && c[i] == '9') {
            c[i] = '0'
            i--
        }
        if (i < 0) return "1" + String(c)
        c[i]++
        return String(c)
    }
}
