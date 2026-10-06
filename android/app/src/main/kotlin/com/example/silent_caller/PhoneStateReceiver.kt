package com.example.silent_caller

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.telephony.TelephonyManager
import android.util.Log

/**
 * Fallback path for devices below Android 10, or where the screening role was
 * declined. Requires READ_PHONE_STATE + READ_CALL_LOG to see the incoming
 * number, and Do Not Disturb access to touch the ringer.
 *
 * Two things it cannot do, both of which the screening path handles properly:
 * the broadcast lands a moment after the ring starts, so a short burst of
 * ringtone can escape; and it has no way to decline a call, so a "reject" rule
 * degrades to silencing.
 *
 * Security note: a receiver for a system broadcast has to be exported, which
 * means any app on the device can also send it a forged PHONE_STATE intent
 * naming any number it likes. Left unchecked that is a way to mute somebody's
 * ringer on demand. So before acting we ask the telephony service what is
 * actually happening - a forged intent cannot change that answer.
 */
class PhoneStateReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        // The watchdog alarm. Restoring the ringer is always the safe
        // direction, so this needs no authenticity check.
        if (intent.action == ACTION_RESTORE_RINGER) {
            Log.w(TAG, "Watchdog fired; restoring the ringer")
            RingerGuard.restore(context)
            return
        }

        if (intent.action != TelephonyManager.ACTION_PHONE_STATE_CHANGED) return

        when (intent.getStringExtra(TelephonyManager.EXTRA_STATE)) {
            TelephonyManager.EXTRA_STATE_RINGING -> {
                // When screening is live it has already handled this call
                // silently; touching the ringer here would only fight it.
                if (Roles.screeningActive(context)) return

                if (!reallyRinging(context)) {
                    Log.w(TAG, "Ignoring PHONE_STATE: the line is not ringing")
                    return
                }

                @Suppress("DEPRECATION")
                val number = intent.getStringExtra(TelephonyManager.EXTRA_INCOMING_NUMBER)
                val verdict = Decision.evaluate(context, number)
                if (!verdict.silenced) return

                Log.i(TAG, "${verdict.outcome} for $number - ${verdict.reason}")
                val vibrate = verdict.outcome == Decision.Outcome.VIBRATE
                if (!RingerGuard.silence(context, vibrate)) return

                // The ringer itself is now buzzing in vibrate mode, so don't
                // let Aftermath add a second, competing pattern.
                val reported = if (vibrate) {
                    verdict.copy(outcome = Decision.Outcome.SILENCE)
                } else {
                    verdict
                }
                Aftermath.apply(context, reported, number, METHOD)
            }

            TelephonyManager.EXTRA_STATE_IDLE,
            TelephonyManager.EXTRA_STATE_OFFHOOK -> RingerGuard.restore(context)
        }
    }

    /**
     * Cross-checks the broadcast against the real call state. Without phone
     * permission we cannot tell, and we also could not have read the number,
     * so the honest answer is no.
     */
    private fun reallyRinging(context: Context): Boolean {
        if (!Roles.hasPhonePermissions(context)) return false
        return try {
            val telephony = context.getSystemService(TelephonyManager::class.java)
            @Suppress("DEPRECATION")
            telephony?.callState == TelephonyManager.CALL_STATE_RINGING
        } catch (e: Exception) {
            Log.e(TAG, "Could not read the call state", e)
            false
        }
    }

    companion object {
        const val ACTION_RESTORE_RINGER = "com.example.silent_caller.RESTORE_RINGER"
        private const val TAG = "SilentCaller"
        private const val METHOD = "ringer"
    }
}
