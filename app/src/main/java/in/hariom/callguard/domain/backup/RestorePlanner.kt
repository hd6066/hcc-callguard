package `in`.hariom.callguard.domain.backup

import `in`.hariom.callguard.domain.model.NormalizedNumber
import `in`.hariom.callguard.domain.number.PhoneNumberNormalizer

enum class RestoreMode {
    /** Adds what is new and keeps everything the user has. */
    MERGE,

    /** Clears the five lists first, then restores the file. */
    REPLACE
}

/** [removed] is how many current entries a Replace would delete from this section. */
data class SectionPlan<T>(val toAdd: List<T>, val duplicates: Int, val removed: Int)

data class RestorePlan(
    val mode: RestoreMode,
    val whitelist: SectionPlan<BackupNumber>,
    val blacklist: SectionPlan<BackupNumber>,
    val firewallRules: SectionPlan<BackupFirewallRule>,
    val schedules: SectionPlan<BackupSchedule>,
    val profiles: SectionPlan<BackupProfile>
) {
    val totalToAdd: Int
        get() = whitelist.toAdd.size + blacklist.toAdd.size + firewallRules.toAdd.size +
            schedules.toAdd.size + profiles.toAdd.size

    val totalDuplicates: Int
        get() = whitelist.duplicates + blacklist.duplicates + firewallRules.duplicates +
            schedules.duplicates + profiles.duplicates

    val totalRemoved: Int
        get() = whitelist.removed + blacklist.removed + firewallRules.removed +
            schedules.removed + profiles.removed
}

/** Works out what a restore would do without touching any data. */
object RestorePlanner {

    fun plan(incoming: BackupData, current: BackupData, mode: RestoreMode): RestorePlan {
        val replace = mode == RestoreMode.REPLACE
        // Replace compares the file only with itself, because the current entries go away first.
        val base = if (replace) BackupData() else current

        return RestorePlan(
            mode = mode,
            whitelist = planNumbers(incoming.whitelist, base.whitelist, removed(replace, current.whitelist.size)),
            blacklist = planNumbers(incoming.blacklist, base.blacklist, removed(replace, current.blacklist.size)),
            firewallRules = planByKey(
                incoming.firewallRules, base.firewallRules, removed(replace, current.firewallRules.size)
            ) { "${it.type.name}|${it.value.trim().lowercase()}|${it.threshold}|${it.windowMinutes}" },
            schedules = planByKey(
                incoming.schedules, base.schedules, removed(replace, current.schedules.size)
            ) {
                val days = it.days.map { day -> day.value }.sorted().joinToString(",")
                "$days|${it.startMinute}|${it.endMinute}|${it.mode.name}|${it.profileName?.trim()?.lowercase().orEmpty()}"
            },
            profiles = planByKey(
                incoming.profiles, base.profiles, removed(replace, current.profiles.size)
            ) { it.name.trim().lowercase() }
        )
    }

    private fun removed(replace: Boolean, currentSize: Int) = if (replace) currentSize else 0

    private fun planNumbers(
        incoming: List<BackupNumber>,
        existing: List<BackupNumber>,
        removed: Int
    ): SectionPlan<BackupNumber> {
        val seen = HashMap<String, MutableList<NormalizedNumber.Valid>>()
        fun remember(number: NormalizedNumber.Valid) {
            seen.getOrPut(number.matchKey) { mutableListOf() }.add(number)
        }
        fun known(number: NormalizedNumber.Valid) =
            seen[number.matchKey].orEmpty().any { PhoneNumberNormalizer.areSameNumber(it, number) }

        existing.forEach { (PhoneNumberNormalizer.normalize(it.number) as? NormalizedNumber.Valid)?.let(::remember) }

        val toAdd = mutableListOf<BackupNumber>()
        var duplicates = 0
        incoming.forEach { entry ->
            val number = PhoneNumberNormalizer.normalize(entry.number) as? NormalizedNumber.Valid
            if (number == null || known(number)) {
                duplicates++
            } else {
                toAdd += entry
                remember(number)
            }
        }
        return SectionPlan(toAdd, duplicates, removed)
    }

    private fun <T> planByKey(
        incoming: List<T>,
        existing: List<T>,
        removed: Int,
        key: (T) -> String
    ): SectionPlan<T> {
        val seen = existing.map(key).toMutableSet()
        val toAdd = mutableListOf<T>()
        var duplicates = 0
        incoming.forEach { entry ->
            if (seen.add(key(entry))) toAdd += entry else duplicates++
        }
        return SectionPlan(toAdd, duplicates, removed)
    }
}
