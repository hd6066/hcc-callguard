package `in`.hariom.callguard.service

import android.telecom.Call
import android.telecom.CallScreeningService

/**
 * Declared so Android can offer ROLE_CALL_SCREENING to HCC CALLGUARD.
 *
 * Phase 2 only: every call is allowed. The decision engine and real blocking arrive
 * in Phase 3. A default CallResponse allows the call and changes nothing.
 */
class HccCallScreeningService : CallScreeningService() {

    override fun onScreenCall(callDetails: Call.Details) {
        respondToCall(callDetails, CallResponse.Builder().build())
    }
}
