package `in`.hariom.callguard.domain.model

enum class ProtectionMode {
    STRICT,
    SMART;

    companion object {
        /** Unknown or missing values fall back to the less aggressive [SMART]. */
        fun fromName(name: String?): ProtectionMode =
            entries.firstOrNull { it.name == name } ?: SMART
    }
}
