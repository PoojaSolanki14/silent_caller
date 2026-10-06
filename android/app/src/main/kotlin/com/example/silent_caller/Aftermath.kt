package com.example.silent_caller

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.telephony.SmsManager
import android.util.Log
import androidx.core.app.NotificationCompat

/**
 * Everything that happens *after* [Decision] has ruled on a call: record it,
 * buzz, notify, and text back. Both the screening service and the fallback
 * receiver call this, so the two paths behave identically.
 */
object Aftermath {

    private const val TAG = "SilentCaller"
    private const val CHANNEL_ID = "silenced_calls"
    private const val NOTIFICATION_ID_BASE = 8100

    fun apply(
        context: Context,
        verdict: Decision.Verdict,
        incoming: String?,
        method: String,
    ) {
        if (!verdict.silenced) return
        val settings = Store.settings(context)
        val number = incoming?.takeIf { it.isNotBlank() } ?: verdict.name

        Store.recordOutcome(
            context = context,
            name = verdict.name,
            number = number,
            action = verdict.outcome.name.lowercase(),
            method = method,
        )

        if (verdict.outcome == Decision.Outcome.VIBRATE) buzz(context)

        if (settings.notifyOnSilence) notify(context, verdict, number)

        // Only text people who are actually on the list. Auto-replying to every
        // silenced unknown number would be answering spam with your number.
        if (settings.autoReplyEnabled && verdict.rule != null) {
            sendAutoReply(context, number, settings.autoReplyMessage)
        }
    }

    // ---- vibrate -------------------------------------------------------

    private fun buzz(context: Context) {
        try {
            val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val manager = context.getSystemService(VibratorManager::class.java)
                manager?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            } ?: return

            // Two short pulses, repeated twice: reads as "someone is calling"
            // without being mistaken for the real ringtone pattern.
            val timings = longArrayOf(0, 220, 180, 220, 700, 220, 180, 220)
            val amplitudes = intArrayOf(0, 180, 0, 180, 0, 180, 0, 180)
            vibrator.vibrate(
                VibrationEffect.createWaveform(timings, amplitudes, -1)
            )
        } catch (e: Exception) {
            Log.e(TAG, "Vibrate failed", e)
        }
    }

    // ---- notification --------------------------------------------------

    private fun notify(
        context: Context,
        verdict: Decision.Verdict,
        number: String,
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            !Roles.granted(context, Manifest.permission.POST_NOTIFICATIONS)
        ) return

        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        ensureChannel(manager, context)

        val verb = when (verdict.outcome) {
            Decision.Outcome.REJECT -> "Declined"
            Decision.Outcome.VIBRATE -> "Vibrated for"
            else -> "Silenced"
        }
        val title = "$verb a call from ${verdict.name}"

        val open = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_status_silenced)
            .setContentTitle(title)
            .setContentText("$number - ${verdict.reason}")
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setAutoCancel(true)
            .setContentIntent(open)
            .build()

        try {
            manager.notify(
                NOTIFICATION_ID_BASE + (number.hashCode() and 0xFF),
                notification,
            )
        } catch (e: SecurityException) {
            Log.w(TAG, "Notification blocked", e)
        }
    }

    private fun ensureChannel(manager: NotificationManager, context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                "Silenced calls",
                // Low importance on purpose: a notification about a silenced
                // call must not itself make a sound.
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Tells you afterwards when a call was silenced"
                setShowBadge(true)
            },
        )
    }

    // ---- auto reply ----------------------------------------------------

    private fun sendAutoReply(context: Context, number: String, message: String) {
        if (!Roles.granted(context, Manifest.permission.SEND_SMS)) {
            Log.w(TAG, "Auto-reply skipped: no SEND_SMS permission")
            return
        }
        if (message.isBlank()) return

        // Every auto-reply is a billable SMS. One per caller per cooldown
        // window, so a run of calls cannot turn into a run of charges.
        val digits = Store.normalize(number)
        val lastReply = Store.lastAutoReplyAt(context, digits)
        if (lastReply != null) {
            val elapsed = System.currentTimeMillis() - lastReply
            if (elapsed in 0..Store.AUTO_REPLY_COOLDOWN_MS) {
                Log.i(TAG, "Auto-reply skipped: already replied recently")
                return
            }
        }

        try {
            val sms = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                context.getSystemService(SmsManager::class.java)
            } else {
                @Suppress("DEPRECATION")
                SmsManager.getDefault()
            } ?: return

            val parts = sms.divideMessage(message)
            if (parts.size == 1) {
                sms.sendTextMessage(number, null, message, null, null)
            } else {
                sms.sendMultipartTextMessage(number, null, parts, null, null)
            }
            Store.recordAutoReply(context, digits, System.currentTimeMillis())
            Log.i(TAG, "Auto-reply sent to $number")
        } catch (e: Exception) {
            Log.e(TAG, "Auto-reply failed", e)
        }
    }
}
