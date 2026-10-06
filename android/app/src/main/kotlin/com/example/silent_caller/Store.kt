package com.example.silent_caller

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.security.MessageDigest
import java.util.UUID

/** What to do with a call from a listed contact. */
enum class RuleAction {
    SILENT,
    VIBRATE,
    REJECT;

    val wire: String get() = name.lowercase()

    companion object {
        fun parse(raw: String?): RuleAction =
            entries.firstOrNull { it.wire == raw?.lowercase() } ?: SILENT
    }
}

data class Rule(
    val name: String,
    val number: String,
    val action: RuleAction = RuleAction.SILENT,
) {
    val digits: String get() = Store.normalize(number)
}

data class Schedule(
    val enabled: Boolean = false,
    /** Minutes past midnight. */
    val startMinute: Int = 22 * 60,
    val endMinute: Int = 7 * 60,
    /** ISO weekdays, 1 = Monday .. 7 = Sunday. */
    val days: Set<Int> = setOf(1, 2, 3, 4, 5, 6, 7),
) {
    /** Handles windows that wrap past midnight, e.g. 22:00 to 07:00. */
    fun contains(isoDay: Int, minuteOfDay: Int): Boolean {
        if (!days.contains(isoDay)) return false
        return if (startMinute <= endMinute) {
            minuteOfDay >= startMinute && minuteOfDay < endMinute
        } else {
            minuteOfDay >= startMinute || minuteOfDay < endMinute
        }
    }
}

data class Settings(
    val enabled: Boolean = true,
    val silenceUnknown: Boolean = false,
    val repeatBypass: Boolean = true,
    val repeatWindowMinutes: Int = 3,
    val schedule: Schedule = Schedule(),
    val autoReplyEnabled: Boolean = false,
    val autoReplyMessage: String = "Can't talk right now - I'll call you back.",
    val notifyOnSilence: Boolean = true,
)

/**
 * Everything the background components need, in native SharedPreferences.
 *
 * The screening service, the broadcast receiver and the quick settings tile are
 * all started by the system while the Flutter engine is dead, so Dart can never
 * be the source of truth. Dart writes through the MethodChannel; this is the
 * only copy that matters.
 */
object Store {
    private const val PREFS = "silent_caller_prefs"
    private const val KEY_RULES = "rules"
    private const val KEY_SETTINGS = "settings"
    private const val KEY_LOG = "log"
    private const val KEY_RECENT = "recent_calls"
    private const val KEY_REPLIED = "recent_replies"
    private const val KEY_SALT = "fingerprint_salt"

    /** Two numbers are "the same" if one ends with the other and they share at
     *  least this many digits. Handles +91 98765 43210 vs 098765 43210. */
    const val MIN_MATCH_DIGITS = 7

    private const val LOG_LIMIT = 60
    private const val RECENT_LIMIT = 40

    /** Don't text the same person again inside this window. */
    const val AUTO_REPLY_COOLDOWN_MS = 30 * 60_000L

    fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun normalize(raw: String?): String = raw?.filter { it.isDigit() } ?: ""

    // ---- rules ---------------------------------------------------------

    fun rulesJson(context: Context): String =
        prefs(context).getString(KEY_RULES, "[]") ?: "[]"

    fun saveRulesJson(context: Context, json: String) {
        prefs(context).edit().putString(KEY_RULES, json).apply()
    }

    fun rules(context: Context): List<Rule> = try {
        val array = JSONArray(rulesJson(context))
        (0 until array.length()).map { i ->
            val o = array.getJSONObject(i)
            Rule(
                name = o.optString("name"),
                number = o.optString("number"),
                action = RuleAction.parse(o.optString("action")),
            )
        }
    } catch (e: Exception) {
        emptyList()
    }

    fun matchingRule(context: Context, incomingDigits: String): Rule? {
        if (incomingDigits.length < MIN_MATCH_DIGITS) return null
        return rules(context).firstOrNull { rule ->
            digitsMatch(incomingDigits, rule.digits)
        }
    }

    /**
     * Pure matching rule, extracted so it can be unit tested. Leading zeros
     * (a trunk "0" or international "00" prefix) are ignored on both sides,
     * so "098765 43210" matches "+91 98765 43210".
     */
    fun digitsMatch(incomingDigits: String, ruleDigits: String): Boolean {
        val incoming = incomingDigits.trimStart('0')
        val rule = ruleDigits.trimStart('0')
        return incoming.length >= MIN_MATCH_DIGITS &&
            rule.length >= MIN_MATCH_DIGITS &&
            (incoming.endsWith(rule) || rule.endsWith(incoming))
    }

    // ---- settings ------------------------------------------------------

    fun settingsJson(context: Context): String =
        prefs(context).getString(KEY_SETTINGS, null) ?: encode(Settings())

    fun saveSettingsJson(context: Context, json: String) {
        prefs(context).edit().putString(KEY_SETTINGS, json).apply()
    }

    fun settings(context: Context): Settings = try {
        decode(JSONObject(settingsJson(context)))
    } catch (e: Exception) {
        Settings()
    }

    /** Used by the quick settings tile, which only flips the master switch. */
    fun setEnabled(context: Context, value: Boolean) {
        val current = settings(context)
        saveSettingsJson(context, encode(current.copy(enabled = value)))
    }

    fun isEnabled(context: Context): Boolean = settings(context).enabled

    private fun decode(o: JSONObject): Settings {
        val defaults = Settings()
        val scheduleObject = o.optJSONObject("schedule")
        val schedule = if (scheduleObject == null) defaults.schedule else {
            val daysArray = scheduleObject.optJSONArray("days")
            Schedule(
                enabled = scheduleObject.optBoolean("enabled", false),
                startMinute = scheduleObject.optInt("startMinute", 22 * 60),
                endMinute = scheduleObject.optInt("endMinute", 7 * 60),
                days = if (daysArray == null) defaults.schedule.days else
                    (0 until daysArray.length()).map { daysArray.getInt(it) }.toSet(),
            )
        }
        return Settings(
            enabled = o.optBoolean("enabled", defaults.enabled),
            silenceUnknown = o.optBoolean("silenceUnknown", defaults.silenceUnknown),
            repeatBypass = o.optBoolean("repeatBypass", defaults.repeatBypass),
            repeatWindowMinutes = o.optInt(
                "repeatWindowMinutes",
                defaults.repeatWindowMinutes,
            ),
            schedule = schedule,
            autoReplyEnabled = o.optBoolean(
                "autoReplyEnabled",
                defaults.autoReplyEnabled,
            ),
            autoReplyMessage = o.optString("autoReplyMessage")
                .ifBlank { defaults.autoReplyMessage },
            notifyOnSilence = o.optBoolean(
                "notifyOnSilence",
                defaults.notifyOnSilence,
            ),
        )
    }

    fun encode(s: Settings): String = JSONObject().apply {
        put("enabled", s.enabled)
        put("silenceUnknown", s.silenceUnknown)
        put("repeatBypass", s.repeatBypass)
        put("repeatWindowMinutes", s.repeatWindowMinutes)
        put("autoReplyEnabled", s.autoReplyEnabled)
        put("autoReplyMessage", s.autoReplyMessage)
        put("notifyOnSilence", s.notifyOnSilence)
        put(
            "schedule",
            JSONObject().apply {
                put("enabled", s.schedule.enabled)
                put("startMinute", s.schedule.startMinute)
                put("endMinute", s.schedule.endMinute)
                put("days", JSONArray(s.schedule.days.sorted()))
            },
        )
    }.toString()

    // ---- caller fingerprints -------------------------------------------

    /**
     * Repeat detection and the auto-reply cooldown only ever need to know
     * "have I seen this number before?", never the number itself. So we key
     * those maps by a salted hash: the app ends up holding no readable record
     * of who called, only of who it acted on.
     *
     * The salt is generated once per install and never leaves the device.
     */
    private fun salt(context: Context): String {
        val prefs = prefs(context)
        prefs.getString(KEY_SALT, null)?.let { return it }
        val generated = UUID.randomUUID().toString()
        prefs.edit().putString(KEY_SALT, generated).apply()
        return generated
    }

    fun fingerprint(context: Context, digits: String): String {
        if (digits.isEmpty()) return ""
        val hash = MessageDigest.getInstance("SHA-256")
            .digest((salt(context) + digits).toByteArray())
        return hash.take(12).joinToString("") { "%02x".format(it.toInt() and 0xFF) }
    }

    // ---- repeat-caller memory ------------------------------------------

    /** When we last saw a call from this number, or null if unseen. */
    fun lastCallAt(context: Context, digits: String): Long? =
        readStamp(context, KEY_RECENT, fingerprint(context, digits))

    fun recordCall(context: Context, digits: String, at: Long) =
        writeStamp(context, KEY_RECENT, fingerprint(context, digits), at)

    // ---- auto-reply throttling -----------------------------------------

    fun lastAutoReplyAt(context: Context, digits: String): Long? =
        readStamp(context, KEY_REPLIED, fingerprint(context, digits))

    fun recordAutoReply(context: Context, digits: String, at: Long) =
        writeStamp(context, KEY_REPLIED, fingerprint(context, digits), at)

    // ---- shared timestamp-map plumbing ---------------------------------

    private fun readStamp(context: Context, key: String, id: String): Long? {
        if (id.isEmpty()) return null
        val map = try {
            JSONObject(prefs(context).getString(key, "{}") ?: "{}")
        } catch (e: Exception) {
            return null
        }
        return if (map.has(id)) map.optLong(id) else null
    }

    private fun writeStamp(context: Context, key: String, id: String, at: Long) {
        if (id.isEmpty()) return
        val map = try {
            JSONObject(prefs(context).getString(key, "{}") ?: "{}")
        } catch (e: Exception) {
            JSONObject()
        }
        map.put(id, at)

        // Keep it from growing without bound: drop the oldest entries.
        if (map.length() > RECENT_LIMIT) {
            val byAge = map.keys().asSequence().toList().sortedBy { map.optLong(it) }
            byAge.take(map.length() - RECENT_LIMIT).forEach(map::remove)
        }
        prefs(context).edit().putString(key, map.toString()).apply()
    }

    // ---- activity log --------------------------------------------------

    fun logJson(context: Context): String =
        prefs(context).getString(KEY_LOG, "[]") ?: "[]"

    fun recordOutcome(
        context: Context,
        name: String,
        number: String,
        action: String,
        method: String,
    ) {
        val entry = JSONObject().apply {
            put("name", name)
            put("number", number)
            put("action", action)
            put("method", method)
            put("at", System.currentTimeMillis())
        }
        val existing = try { JSONArray(logJson(context)) } catch (e: Exception) { JSONArray() }
        val trimmed = JSONArray().put(entry)
        for (i in 0 until minOf(existing.length(), LOG_LIMIT - 1)) {
            trimmed.put(existing.get(i))
        }
        prefs(context).edit().putString(KEY_LOG, trimmed.toString()).apply()
    }

    fun clearLog(context: Context) {
        prefs(context).edit().remove(KEY_LOG).apply()
    }

    // ---- backup --------------------------------------------------------

    /** Only rules and settings travel; the salt and the fingerprint maps
     *  are per-install and deliberately left behind. */
    fun exportJson(context: Context): String = JSONObject().apply {
        put("version", 1)
        put("exportedAt", System.currentTimeMillis())
        put("rules", JSONArray(rulesJson(context)))
        put("settings", JSONObject(settingsJson(context)))
    }.toString(2)

    /** Returns the number of rules restored, or -1 if the file made no sense. */
    fun importJson(context: Context, raw: String): Int = try {
        val root = JSONObject(raw)
        val rules = root.getJSONArray("rules")
        saveRulesJson(context, rules.toString())
        root.optJSONObject("settings")?.let {
            saveSettingsJson(context, it.toString())
        }
        rules.length()
    } catch (e: Exception) {
        -1
    }
}
