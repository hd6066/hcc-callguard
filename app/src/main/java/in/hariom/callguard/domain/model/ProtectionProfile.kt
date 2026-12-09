package `in`.hariom.callguard.domain.model

data class ProtectionProfile(
    val id: Long,
    val name: String,
    val mode: ProtectionMode,
    val rules: SmartRules,
    val createdAtMillis: Long
)

sealed interface ProfileSaveResult {
    data class Saved(val id: Long) : ProfileSaveResult
    data object BlankName : ProfileSaveResult
    data object DuplicateName : ProfileSaveResult
}
