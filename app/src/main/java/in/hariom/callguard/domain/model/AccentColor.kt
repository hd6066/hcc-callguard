package `in`.hariom.callguard.domain.model

enum class AccentColor {
    BLUE,
    PURPLE,
    TEAL;

    companion object {
        /** Unknown or missing values fall back to [BLUE]. */
        fun fromName(name: String?): AccentColor =
            entries.firstOrNull { it.name == name } ?: BLUE
    }
}
