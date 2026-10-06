package com.example.silent_caller

import android.os.Build
import android.telecom.Call
import android.telecom.CallScreeningService
import android.util.Log
import androidx.annotation.RequiresApi

/**
 * Primary mechanism (Android 10+).
 *
 * The system hands us every incoming call *before it rings*. We answer with
 * setSilenceCall(true) for listed callers: the call still arrives, still shows
 * on screen, still lands in the call log - it just makes no sound. No
 * Do-Not-Disturb access and no READ_CALL_LOG needed.
 */
@RequiresApi(Build.VERSION_CODES.N)
class SilentCallScreeningService : CallScreeningService() {

    override fun onScreenCall(details: Call.Details) {
        val response = CallResponse.Builder()

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                details.callDirection == Call.Details.DIRECTION_INCOMING
            ) {
                val number = details.handle?.schemeSpecificPart
                val verdict = Decision.evaluate(this, number)
                Log.i(TAG, "${verdict.outcome} for $number - ${verdict.reason}")

                when (verdict.outcome) {
                    Decision.Outcome.RING -> Unit

                    // Vibrate is the ringtone silenced plus our own buzz, fired
                    // from Aftermath - the screening API has no vibrate mode.
                    Decision.Outcome.SILENCE,
                    Decision.Outcome.VIBRATE -> response.setSilenceCall(true)

                    Decision.Outcome.REJECT -> {
                        response.setDisallowCall(true)
                        response.setRejectCall(true)
                        // Keep the call log entry so a declined call is still
                        // visible after the fact.
                        response.setSkipCallLog(false)
                        response.setSkipNotification(true)
                    }
                }

                respondToCall(details, response.build())
                Aftermath.apply(this, verdict, number, METHOD)
                return
            }
        } catch (e: Exception) {
            // Never let a bug in here swallow somebody's call.
            Log.e(TAG, "onScreenCall failed", e)
        }

        respondToCall(details, response.build())
    }

    private companion object {
        const val TAG = "SilentCaller"
        const val METHOD = "screening"
    }
}
