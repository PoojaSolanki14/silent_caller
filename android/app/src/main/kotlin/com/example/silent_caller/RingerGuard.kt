package com.example.silent_caller

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.util.Log

/**
 * Fallback mechanism for Android 7-9, where CallScreeningService.setSilenceCall
 * does not exist. Drops the ringer for the duration of the call and puts it
 * back afterwards.
 *
 * The previous mode is persisted, not held in memory, because the process can
 * be killed between the RINGING and IDLE broadcasts.
 */
object RingerGuard {
    private const val KEY_PREVIOUS_MODE = "previous_ringer_mode"
    private const val TAG = "SilentCaller"

    /**
     * A muted ringer must never be able to outlive the call that caused it.
     * If the IDLE broadcast never arrives - the process was killed, the
     * broadcast was lost, or somebody forged the RINGING - this alarm puts the
     * ringer back anyway.
     */
    private const val WATCHDOG_MS = 2 * 60_000L

    fun hasDndAccess(context: Context): Boolean {
        val nm = context.getSystemService(NotificationManager::class.java)
            ?: return false
        return nm.isNotificationPolicyAccessGranted
    }

    /**
     * @param vibrate leave the phone buzzing instead of fully silent.
     * @return true if the ringer was actually changed.
     */
    fun silence(context: Context, vibrate: Boolean): Boolean {
        if (!hasDndAccess(context)) {
            Log.w(TAG, "Cannot silence: no Do Not Disturb access")
            return false
        }
        val audio = context.getSystemService(AudioManager::class.java) ?: return false
        val target = if (vibrate) {
            AudioManager.RINGER_MODE_VIBRATE
        } else {
            AudioManager.RINGER_MODE_SILENT
        }
        val current = audio.ringerMode
        if (current == target) return true

        Store.prefs(context).edit().putInt(KEY_PREVIOUS_MODE, current).apply()
        audio.ringerMode = target
        armWatchdog(context)
        return true
    }

    fun restore(context: Context) {
        val prefs = Store.prefs(context)
        if (!prefs.contains(KEY_PREVIOUS_MODE)) return
        val previous = prefs.getInt(KEY_PREVIOUS_MODE, AudioManager.RINGER_MODE_NORMAL)
        prefs.edit().remove(KEY_PREVIOUS_MODE).apply()
        cancelWatchdog(context)

        if (!hasDndAccess(context)) return
        val audio = context.getSystemService(AudioManager::class.java) ?: return
        audio.ringerMode = previous
        Log.i(TAG, "Ringer restored to $previous")
    }

    // ---- watchdog ------------------------------------------------------

    private fun watchdogIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context,
        REQUEST_WATCHDOG,
        Intent(context, PhoneStateReceiver::class.java)
            .setAction(PhoneStateReceiver.ACTION_RESTORE_RINGER),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun armWatchdog(context: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        try {
            // Inexact on purpose: this is a safety net, not a deadline, and an
            // inexact alarm needs no extra permission.
            alarms.set(
                AlarmManager.RTC_WAKEUP,
                System.currentTimeMillis() + WATCHDOG_MS,
                watchdogIntent(context),
            )
        } catch (e: Exception) {
            Log.e(TAG, "Could not arm the ringer watchdog", e)
        }
    }

    private fun cancelWatchdog(context: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        alarms.cancel(watchdogIntent(context))
    }

    private const val REQUEST_WATCHDOG = 7301
}
