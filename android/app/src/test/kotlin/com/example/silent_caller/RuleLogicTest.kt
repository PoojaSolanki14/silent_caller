package com.example.silent_caller

import java.util.Calendar
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class RuleLogicTest {

    private fun min(h: Int, m: Int = 0) = h * 60 + m
    private val all = setOf(1, 2, 3, 4, 5, 6, 7)

    // ---- RuleAction ----
    @Test fun actionParsesKnownValuesCaseInsensitively() {
        assertEquals(RuleAction.VIBRATE, RuleAction.parse("vibrate"))
        assertEquals(RuleAction.REJECT, RuleAction.parse("REJECT"))
        assertEquals(RuleAction.SILENT, RuleAction.parse("silent"))
    }

    @Test fun actionFallsBackToSilent() {
        assertEquals(RuleAction.SILENT, RuleAction.parse(null))
        assertEquals(RuleAction.SILENT, RuleAction.parse(""))
        assertEquals(RuleAction.SILENT, RuleAction.parse("explode"))
    }

    @Test fun actionWireNamesMatchDart() {
        assertEquals(listOf("silent", "vibrate", "reject"), RuleAction.entries.map { it.wire })
    }

    // ---- normalisation / matching ----
    @Test fun normalizeKeepsDigitsOnly() {
        assertEquals("919876543210", Store.normalize("+91 (98765) 43210"))
        assertEquals("", Store.normalize(null))
        assertEquals("", Store.normalize("private"))
    }

    @Test fun ruleDigitsUseNormalize() {
        assertEquals("9876543210", Rule("A", "98765-43210").digits)
    }

    @Test fun matchesCountryCodeAndTrunkPrefixVariants() {
        assertTrue(Store.digitsMatch("919876543210", "9876543210"))
        assertTrue(Store.digitsMatch("9876543210", "919876543210"))
        assertTrue(Store.digitsMatch("919876543210", "09876543210".drop(1)))
    }

    @Test fun differentNumbersDoNotMatch() {
        assertFalse(Store.digitsMatch("9876543210", "9876543211"))
        assertFalse(Store.digitsMatch("0198765432", "9198765433"))
    }

    @Test
    fun leadingZeroPrefixesAreIgnored() {
        assertTrue(Store.digitsMatch("919876543210", "09876543210"))
        assertTrue(Store.digitsMatch("09876543210", "919876543210"))
        assertTrue(Store.digitsMatch("00919876543210", "9876543210"))
        // Zeros alone never match, and a different number still does not.
        assertFalse(Store.digitsMatch("0000000000", "0000000000"))
        assertFalse(Store.digitsMatch("09876543211", "919876543210"))
    }

    @Test fun shortNumbersNeverMatch() {
        assertFalse(Store.digitsMatch("123456", "123456"))
        assertFalse(Store.digitsMatch("9876543210", "3210"))
        assertFalse(Store.digitsMatch("3210", "9876543210"))
        assertFalse(Store.digitsMatch("", ""))
    }

    @Test fun exactlyMinDigitsMatches() {
        assertTrue(Store.digitsMatch("1234567", "1234567"))
    }

    // ---- repeat window ----
    @Test fun repeatInsideWindow() {
        val now = 10_000_000L
        assertTrue(Decision.isRepeat(now - 60_000, now, 3))
        assertTrue(Decision.isRepeat(now, now, 3))
    }

    @Test fun repeatWindowBoundariesForOneAndFifteenMinutes() {
        val now = 100_000_000L
        assertTrue(Decision.isRepeat(now - 60_000L, now, 1))
        assertFalse(Decision.isRepeat(now - 60_001L, now, 1))
        assertTrue(Decision.isRepeat(now - 15 * 60_000L, now, 15))
        assertFalse(Decision.isRepeat(now - 15 * 60_000L - 1, now, 15))
    }

    @Test fun repeatIgnoresTimestampsInTheFuture() {
        assertFalse(Decision.isRepeat(2_000_000L, 1_000_000L, 15))
    }

    // ---- schedule ----
    @Test fun daytimeWindow() {
        val s = Schedule(true, min(9), min(17), all)
        assertFalse(s.contains(1, min(8, 59)))
        assertTrue(s.contains(1, min(9)))
        assertTrue(s.contains(1, min(16, 59)))
        assertFalse(s.contains(1, min(17)))
    }

    @Test fun windowCrossingMidnight() {
        val s = Schedule(true, min(22), min(7), all)
        assertTrue(s.contains(3, min(22)))
        assertTrue(s.contains(3, min(23, 59)))
        assertTrue(s.contains(3, 0))
        assertTrue(s.contains(3, min(6, 59)))
        assertFalse(s.contains(3, min(7)))
        assertFalse(s.contains(3, min(12)))
        assertFalse(s.contains(3, min(21, 59)))
    }

    @Test fun weekdayFilter() {
        val s = Schedule(true, min(9), min(17), setOf(1, 2, 3, 4, 5))
        assertTrue(s.contains(5, min(10)))
        assertFalse(s.contains(6, min(10)))
        assertFalse(s.contains(7, min(10)))
    }

    @Test fun emptyDaysNeverMatch() {
        assertFalse(Schedule(true, 0, 1439, emptySet()).contains(1, 100))
    }

    @Test fun equalStartAndEndIsEmptyWindow() {
        val s = Schedule(true, min(9), min(9), all)
        assertFalse(s.contains(1, min(9)))
        assertFalse(s.contains(1, min(15)))
    }

    @Test fun wrappedWindowChecksDayOfTheCallNotTheDayItStarted() {
        // Documents current behaviour: with only Friday selected, a Friday
        // 22:00-07:00 window does not cover Saturday 02:00 but does cover
        // Friday 02:00 (the tail of Thursday night's window).
        val s = Schedule(true, min(22), min(7), setOf(5))
        assertTrue(s.contains(5, min(23)))
        assertFalse(s.contains(6, min(2)))
        assertTrue(s.contains(5, min(2)))
    }

    @Test fun isoDayMapping() {
        assertEquals(7, Decision.isoDay(Calendar.SUNDAY))
        assertEquals(1, Decision.isoDay(Calendar.MONDAY))
        assertEquals(5, Decision.isoDay(Calendar.FRIDAY))
        assertEquals(6, Decision.isoDay(Calendar.SATURDAY))
    }

    // ---- verdict ----
    @Test fun verdictSilencedFlag() {
        fun v(o: Decision.Outcome) = Decision.Verdict(o, "n", "r", null)
        assertFalse(v(Decision.Outcome.RING).silenced)
        assertTrue(v(Decision.Outcome.SILENCE).silenced)
        assertTrue(v(Decision.Outcome.VIBRATE).silenced)
        assertTrue(v(Decision.Outcome.REJECT).silenced)
    }

    // ---- serialisation ----
    @Test fun encodeProducesWireFormat() {
        val s = Settings(
            enabled = false, silenceUnknown = true, repeatBypass = false,
            repeatWindowMinutes = 12,
            schedule = Schedule(true, 60, 120, setOf(7, 1, 3)),
            autoReplyEnabled = true, autoReplyMessage = "hi", notifyOnSilence = false,
        )
        val o = JSONObject(Store.encode(s))
        assertFalse(o.getBoolean("enabled"))
        assertTrue(o.getBoolean("silenceUnknown"))
        assertEquals(12, o.getInt("repeatWindowMinutes"))
        assertEquals("hi", o.getString("autoReplyMessage"))
        val sch = o.getJSONObject("schedule")
        assertEquals(60, sch.getInt("startMinute"))
        assertEquals("[1,3,7]", sch.getJSONArray("days").toString())
    }
}
