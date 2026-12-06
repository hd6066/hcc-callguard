package `in`.hariom.callguard.domain.model

enum class ContactsPermissionStatus {
    GRANTED,
    NOT_REQUESTED,
    DENIED,
    PERMANENTLY_DENIED;

    companion object {
        /**
         * Android does not say "permanently denied" directly. The app has asked before,
         * the permission is missing and Android no longer wants us to explain it:
         * the system dialog will not appear again, so the user must use app settings.
         */
        fun resolve(
            granted: Boolean,
            requestedBefore: Boolean,
            shouldShowRationale: Boolean
        ): ContactsPermissionStatus = when {
            granted -> GRANTED
            !requestedBefore -> NOT_REQUESTED
            shouldShowRationale -> DENIED
            else -> PERMANENTLY_DENIED
        }
    }
}
