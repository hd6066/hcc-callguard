package `in`.hariom.callguard.features.protection

import `in`.hariom.callguard.domain.model.ProtectionMode

val ProtectionMode.label: String
    get() = when (this) {
        ProtectionMode.STRICT -> "Strict"
        ProtectionMode.SMART -> "Smart"
    }

val ProtectionMode.description: String
    get() = when (this) {
        ProtectionMode.STRICT ->
            "Blocks numbers that are not saved in your contacts. " +
                "Trusted numbers are allowed. Blacklisted numbers stay blocked."
        ProtectionMode.SMART ->
            "Follows your whitelist, blacklist and firewall rules. " +
                "Your rules are never changed silently."
    }
