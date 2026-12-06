package `in`.hariom.callguard.domain.model

enum class ThemeMode {
    SYSTEM,
    DARK,
    LIGHT;

    companion object {
        /** Unknown or missing values fall back to [SYSTEM]. */
        fun fromName(name: String?): ThemeMode =
            entries.firstOrNull { it.name == name } ?: SYSTEM
    }
}
