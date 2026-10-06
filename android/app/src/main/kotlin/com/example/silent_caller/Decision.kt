package com.example.silent_caller

import android.Manifest
import android.content.Context
import android.net.Uri
import android.provider.ContactsContract
import android.util.Log
import java.util.Calendar

/**
 * The single place that decides what happens to an incoming call. Both the
 * call screening service and the fallback broadcast receiver route through
 * here so the two paths can never disagree.
 */
object Decision {

    enum class Outcome { RING, SILENCE, VIBRATE, REJECT }

    data class Verdict(
        val outcome: Outcome,
        /** Display name for the log and the notification. */
        val name: String,
        /** Why we decided this; shows up in logcat when debugging. */
        val reason: String,
        /** Null when the caller is not on the list (unknown-caller silencing). */
        val rule: Rule?,
    ) {
        val silenced: Boolean get() = outcome != Outcome.RING
    }

    private const val TAG = "SilentCaller"

    fun evaluate(context: Context, incoming: String?): Verdict {
        val settings = Store.settings(context)
        val digits = Store.normalize(incoming)
        val display = incoming?.takeIf { it.isNotBlank() } ?: "Unknown number"

        fun ring(reason: String) = Verdict(Outcome.RING, display, reason, null)

        if (!settings.enabled) return ring("silencing is switched off")

        if (settings.schedule.enabled && !withinSchedule(settings.schedule)) {
            return ring("outside the active hours")
        }

        // Withheld / private / emergency callbacks have no usable number.
        // They always ring.
        if (digits.length < Store.MIN_MATCH_DIGITS) {
            return ring("no usable caller number")
        }

        // The escape hatch: someone calling straight back is treated as
        // urgent, whatever the rules say. Read before recording.
        val previous = Store.lastCallAt(context, digits)
        Store.recordCall(context, digits, System.currentTimeMillis())

        if (settings.repeatBypass && previous != null) {
            if (isRepeat(previous, System.currentTimeMillis(), settings.repeatWindowMinutes)) {
                return ring("repeat call within ${settings.repeatWindowMinutes} min")
            }
        }

        val rule = Store.matchingRule(context, digits)
        if (rule != null) {
            val outcome = when (rule.action) {
                RuleAction.SILENT -> Outcome.SILENCE
                RuleAction.VIBRATE -> Outcome.VIBRATE
                RuleAction.REJECT -> Outcome.REJECT
            }
            val name = rule.name.ifBlank { display }
            return Verdict(outcome, name, "on the silenced list", rule)
        }

        if (settings.silenceUnknown && !isKnownContact(context, incoming)) {
            return Verdict(Outcome.SILENCE, display, "not in your contacts", null)
        }

        return ring("not on the list")
    }

    /** Pure repeat-caller check, extracted so it can be unit tested. */
    fun isRepeat(previousAt: Long, nowAt: Long, windowMinutes: Int): Boolean =
        (nowAt - previousAt) in 0..(windowMinutes * 60_000L)

    /** Calendar is Sunday-first; the UI and storage use ISO (Monday = 1). */
    fun isoDay(calendarDay: Int): Int = when (calendarDay) {
        Calendar.SUNDAY -> 7
        else -> calendarDay - 1
    }

    private fun withinSchedule(schedule: Schedule): Boolean {
        val now = Calendar.getInstance()
        val isoDay = isoDay(now.get(Calendar.DAY_OF_WEEK))
        val minuteOfDay = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        return schedule.contains(isoDay, minuteOfDay)
    }

    /**
     * True when the number belongs to somebody in the address book. Without
     * contacts permission we answer "known", so a missing permission can never
     * silence every caller.
     */
    private fun isKnownContact(context: Context, incoming: String?): Boolean {
        if (incoming.isNullOrBlank()) return true
        if (!Roles.granted(context, Manifest.permission.READ_CONTACTS)) {
            Log.w(TAG, "No contacts permission; treating caller as known")
            return true
        }
        return try {
            val uri = Uri.withAppendedPath(
                ContactsContract.PhoneLookup.CONTENT_FILTER_URI,
                Uri.encode(incoming),
            )
            context.contentResolver.query(
                uri,
                arrayOf(ContactsContract.PhoneLookup._ID),
                null,
                null,
                null,
            )?.use { it.count > 0 } ?: true
        } catch (e: Exception) {
            Log.e(TAG, "Contact lookup failed", e)
            true
        }
    }
}
