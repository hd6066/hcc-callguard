@file:OptIn(ExperimentalMaterial3Api::class)

package `in`.hariom.callguard.features.automation

import android.app.Activity
import android.app.TimePickerDialog
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.provider.ContactsContract
import android.text.format.DateUtils
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.automation.AutomationState
import `in`.hariom.callguard.domain.automation.Schedule
import `in`.hariom.callguard.domain.automation.ScheduleDescriber
import `in`.hariom.callguard.domain.automation.ScheduleDraft
import `in`.hariom.callguard.domain.automation.TemporaryException
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionProfile
import `in`.hariom.callguard.domain.model.SaveResult
import `in`.hariom.callguard.features.lists.readPickedContact
import `in`.hariom.callguard.ui.components.EmptyState
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.ScreenScaffold
import `in`.hariom.callguard.ui.components.SectionHeader
import java.time.DayOfWeek
import java.time.ZonedDateTime
import java.time.format.TextStyle
import java.util.Locale
import kotlinx.coroutines.launch

private val TEMPORARY_MINUTES = listOf(30 to "30 min", 60 to "1 hour", 120 to "2 hours", 480 to "8 hours")
private val EXCEPTION_MINUTES = listOf(60 to "1 hour", 240 to "4 hours", 1_440 to "24 hours", 10_080 to "7 days")

private fun modeLabel(mode: ProtectionMode) = if (mode == ProtectionMode.STRICT) "Strict" else "Smart"

private fun formatMoment(context: Context, moment: ZonedDateTime): String =
    DateUtils.formatDateTime(
        context,
        moment.toInstant().toEpochMilli(),
        DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_SHOW_WEEKDAY or DateUtils.FORMAT_ABBREV_WEEKDAY or
            DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_ABBREV_MONTH
    )

@Composable
fun AutomationScreen(
    onBack: () -> Unit,
    viewModel: AutomationViewModel = hiltViewModel()
) {
    val schedules by viewModel.schedules.collectAsStateWithLifecycle()
    val profiles by viewModel.profiles.collectAsStateWithLifecycle()
    val state by viewModel.automation.collectAsStateWithLifecycle()
    val exceptions by viewModel.exceptions.collectAsStateWithLifecycle()
    val context = LocalContext.current

    var addingSchedule by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf<Schedule?>(null) }
    var deleting by remember { mutableStateOf<Schedule?>(null) }
    var addingException by remember { mutableStateOf(false) }

    ScreenScaffold(title = "Automation", onBack = onBack) { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding),
            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                Text(
                    text = "A schedule switches protection ON when its window starts and puts " +
                        "back what you had when it ends. If you change protection yourself " +
                        "during a window, your choice is kept until the window ends. Android " +
                        "may start a schedule a little late to save battery, but every call is " +
                        "checked against the schedules first. Times use your phone's clock " +
                        "(24-hour).",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }

            item { StatusCard(state = state, context = context) }

            item { SectionHeader("Temporary protection") }
            item {
                TemporaryCard(
                    state = state,
                    context = context,
                    onStart = viewModel::startTemporary,
                    onCancel = viewModel::cancelTemporary
                )
            }

            item { SectionHeader("Schedules") }
            if (schedules.isEmpty()) {
                item {
                    PremiumCard(modifier = Modifier.fillMaxWidth()) {
                        EmptyState(
                            icon = Icons.Filled.Schedule,
                            title = "No schedules",
                            description = "Add a schedule, for example Strict mode every night."
                        )
                    }
                }
            } else {
                items(schedules, key = { it.schedule.id }) { item ->
                    ScheduleCard(
                        item = item,
                        profiles = profiles,
                        context = context,
                        onToggle = { viewModel.setScheduleEnabled(item.schedule.id, it) },
                        onEdit = { editing = item.schedule },
                        onDelete = { deleting = item.schedule }
                    )
                }
            }
            item {
                Button(onClick = { addingSchedule = true }, modifier = Modifier.fillMaxWidth()) {
                    Text("Add schedule")
                }
            }

            item { SectionHeader("Temporary trusted numbers") }
            item {
                Text(
                    text = "Allow a number for a limited time, for example a delivery person. " +
                        "It is removed automatically when the time is up.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            items(exceptions, key = { it.id }) { exception ->
                ExceptionCard(
                    exception = exception,
                    context = context,
                    onDelete = { viewModel.deleteException(exception.id) }
                )
            }
            item {
                Button(onClick = { addingException = true }, modifier = Modifier.fillMaxWidth()) {
                    Text("Add temporary number")
                }
            }
        }
    }

    if (addingSchedule) {
        ScheduleDialog(
            initial = null,
            profiles = profiles,
            onSave = { draft -> viewModel.saveSchedule(null, draft) },
            onDismiss = { addingSchedule = false }
        )
    }
    editing?.let { schedule ->
        ScheduleDialog(
            initial = schedule,
            profiles = profiles,
            onSave = { draft -> viewModel.saveSchedule(schedule.id, draft) },
            onDismiss = { editing = null }
        )
    }
    deleting?.let { schedule ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Text("Delete schedule?") },
            text = { Text("\"${schedule.name}\" will be deleted. If it is running now, your previous protection settings come back.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        viewModel.deleteSchedule(schedule.id)
                        deleting = null
                    }
                ) { Text("Delete") }
            },
            dismissButton = { TextButton(onClick = { deleting = null }) { Text("Cancel") } }
        )
    }
    if (addingException) {
        ExceptionDialog(
            onSave = { number, label, minutes -> viewModel.addException(number, label, minutes) },
            onDismiss = { addingException = false }
        )
    }
}

@Composable
private fun StatusCard(state: AutomationState, context: Context) {
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            if (state.activeKey == null) {
                Text("Nothing is running", style = MaterialTheme.typography.titleMedium)
                Text(
                    text = "Protection is controlled only by you right now.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            } else {
                val until = DateUtils.formatDateTime(
                    context,
                    state.activeUntilMillis,
                    DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_SHOW_WEEKDAY or DateUtils.FORMAT_ABBREV_WEEKDAY
                )
                Text("Running: ${state.activeName}", style = MaterialTheme.typography.titleMedium)
                Text(
                    text = if (state.manualOverride) {
                        "You changed protection yourself, so it stays as you set it until $until."
                    } else {
                        "${modeLabel(state.activeMode)} mode is ON until $until."
                    },
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
    }
}

@Composable
private fun TemporaryCard(
    state: AutomationState,
    context: Context,
    onStart: (ProtectionMode, Int) -> Unit,
    onCancel: () -> Unit
) {
    var mode by remember { mutableStateOf(ProtectionMode.STRICT) }
    val temporary = state.temporary

    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            if (temporary != null) {
                val until = DateUtils.formatDateTime(context, temporary.untilMillis, DateUtils.FORMAT_SHOW_TIME)
                Text(
                    text = "${modeLabel(temporary.mode)} protection is ON until $until.",
                    style = MaterialTheme.typography.bodyLarge
                )
                OutlinedButton(onClick = onCancel) { Text("Stop now") }
            } else {
                Text(
                    text = "Turn protection on for a while. Afterwards it goes back to how it was.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ProtectionMode.entries.forEach { option ->
                        FilterChip(
                            selected = mode == option,
                            onClick = { mode = option },
                            label = { Text(modeLabel(option)) }
                        )
                    }
                }
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    TEMPORARY_MINUTES.forEach { (minutes, label) ->
                        OutlinedButton(onClick = { onStart(mode, minutes) }) { Text(label) }
                    }
                }
                if (mode == ProtectionMode.STRICT) {
                    Text(
                        text = "Strict mode blocks callers who are not saved contacts or trusted.",
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
        }
    }
}

@Composable
private fun ScheduleCard(
    item: ScheduleItem,
    profiles: List<ProtectionProfile>,
    context: Context,
    onToggle: (Boolean) -> Unit,
    onEdit: () -> Unit,
    onDelete: () -> Unit
) {
    val schedule = item.schedule
    val profile = profiles.firstOrNull { it.id == schedule.profileId }
    val what = if (profile != null) "Profile: ${profile.name}" else "${modeLabel(schedule.mode)} mode"
    val status = when {
        !schedule.enabled -> "Off"
        item.activeUntil != null -> "Active now until ${ScheduleDescriber.formatMinute(item.activeUntil.hour * 60 + item.activeUntil.minute)}"
        item.nextStart != null -> "Next start: ${formatMoment(context, item.nextStart)}"
        else -> "Not scheduled"
    }

    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(start = 16.dp, top = 12.dp, end = 8.dp, bottom = 4.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(schedule.name, style = MaterialTheme.typography.titleMedium)
                    Text(
                        text = "${ScheduleDescriber.days(schedule.days)}, " +
                            "${ScheduleDescriber.formatMinute(schedule.startMinute)} to " +
                            ScheduleDescriber.formatMinute(schedule.endMinute),
                        style = MaterialTheme.typography.bodyMedium
                    )
                    Text(
                        text = "$what. $status",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                Switch(
                    checked = schedule.enabled,
                    onCheckedChange = onToggle,
                    modifier = Modifier.padding(end = 8.dp)
                )
            }
            Row {
                IconButton(onClick = onEdit) {
                    Icon(Icons.Filled.Edit, contentDescription = "Edit ${schedule.name}")
                }
                IconButton(onClick = onDelete) {
                    Icon(Icons.Filled.Delete, contentDescription = "Delete ${schedule.name}")
                }
            }
        }
    }
}

@Composable
private fun ExceptionCard(exception: TemporaryException, context: Context, onDelete: () -> Unit) {
    val until = DateUtils.formatDateTime(
        context,
        exception.expiresAtMillis,
        DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_ABBREV_MONTH
    )
    PremiumCard(modifier = Modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier.padding(start = 16.dp, top = 8.dp, bottom = 8.dp, end = 4.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(exception.title, style = MaterialTheme.typography.titleMedium)
                Text(
                    text = "Trusted until $until",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            IconButton(onClick = onDelete) {
                Icon(Icons.Filled.Delete, contentDescription = "Remove ${exception.title}")
            }
        }
    }
}

private fun pickTime(context: Context, minute: Int, onPicked: (Int) -> Unit) {
    TimePickerDialog(
        context,
        { _, hour, min -> onPicked(hour * 60 + min) },
        minute / 60,
        minute % 60,
        true
    ).show()
}

@Composable
private fun ScheduleDialog(
    initial: Schedule?,
    profiles: List<ProtectionProfile>,
    onSave: suspend (ScheduleDraft) -> String?,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var name by remember { mutableStateOf(initial?.name.orEmpty()) }
    var days by remember { mutableStateOf(initial?.days ?: DayOfWeek.values().toSet()) }
    var start by remember { mutableStateOf(initial?.startMinute ?: (22 * 60)) }
    var end by remember { mutableStateOf(initial?.endMinute ?: (6 * 60)) }
    var mode by remember { mutableStateOf(initial?.mode ?: ProtectionMode.STRICT) }
    var profileId by remember { mutableStateOf(initial?.profileId) }
    var error by remember { mutableStateOf<String?>(null) }

    val profile = profiles.firstOrNull { it.id == profileId }
    val effectiveMode = profile?.mode ?: mode

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (initial == null) "Add schedule" else "Edit schedule") },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text("Name (optional)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    DayOfWeek.values().forEach { day ->
                        FilterChip(
                            selected = day in days,
                            onClick = {
                                days = if (day in days) days - day else days + day
                                error = null
                            },
                            label = { Text(day.getDisplayName(TextStyle.SHORT, Locale.getDefault())) }
                        )
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    OutlinedButton(
                        onClick = { pickTime(context, start) { start = it; error = null } },
                        modifier = Modifier.weight(1f)
                    ) { Text("From ${ScheduleDescriber.formatMinute(start)}") }
                    OutlinedButton(
                        onClick = { pickTime(context, end) { end = it; error = null } },
                        modifier = Modifier.weight(1f)
                    ) { Text("To ${ScheduleDescriber.formatMinute(end)}") }
                }
                if (end <= start) {
                    Text(
                        text = "This window runs past midnight and ends the next morning.",
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                Text("Protection mode", style = MaterialTheme.typography.titleMedium)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ProtectionMode.entries.forEach { option ->
                        FilterChip(
                            selected = effectiveMode == option,
                            enabled = profile == null,
                            onClick = { mode = option },
                            label = { Text(modeLabel(option)) }
                        )
                    }
                }
                if (profiles.isNotEmpty()) {
                    Text("Or use a saved profile", style = MaterialTheme.typography.titleMedium)
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        FilterChip(
                            selected = profileId == null,
                            onClick = { profileId = null },
                            label = { Text("None") }
                        )
                        profiles.forEach { option ->
                            FilterChip(
                                selected = profileId == option.id,
                                onClick = { profileId = option.id },
                                label = { Text(option.name) }
                            )
                        }
                    }
                }
                if (effectiveMode == ProtectionMode.STRICT) {
                    Text(
                        text = "Strict mode blocks callers who are not saved contacts or " +
                            "trusted, while this schedule runs.",
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                error?.let { Text(it, color = MaterialTheme.colorScheme.error) }
            }
        },
        confirmButton = {
            TextButton(
                onClick = {
                    scope.launch {
                        val problem = onSave(ScheduleDraft(name, days, start, end, mode, profileId))
                        if (problem == null) onDismiss() else error = problem
                    }
                }
            ) { Text("Save") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } }
    )
}

@Composable
private fun ExceptionDialog(
    onSave: suspend (number: String, label: String, minutes: Int) -> SaveResult,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var number by remember { mutableStateOf("") }
    var label by remember { mutableStateOf("") }
    var minutes by remember { mutableStateOf(EXCEPTION_MINUTES[1].first) }
    var error by remember { mutableStateOf<String?>(null) }

    val picker = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        val uri = result.data?.data
        if (result.resultCode == Activity.RESULT_OK && uri != null) {
            readPickedContact(context, uri)?.let { picked ->
                number = picked.number.orEmpty()
                if (label.isBlank()) label = picked.name.orEmpty()
                error = null
            }
        }
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Add temporary number") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                OutlinedTextField(
                    value = number,
                    onValueChange = { number = it; error = null },
                    label = { Text("Phone number") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                    isError = error != null,
                    supportingText = error?.let { message -> { Text(message) } },
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedTextField(
                    value = label,
                    onValueChange = { label = it },
                    label = { Text("Name (optional)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedButton(
                    onClick = {
                        try {
                            picker.launch(
                                Intent(Intent.ACTION_PICK, ContactsContract.CommonDataKinds.Phone.CONTENT_URI)
                            )
                        } catch (notFound: ActivityNotFoundException) {
                            error = "No contacts app was found."
                        }
                    }
                ) { Text("Choose from contacts") }
                Text("Trust it for", style = MaterialTheme.typography.titleMedium)
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    EXCEPTION_MINUTES.forEach { (value, text) ->
                        FilterChip(
                            selected = minutes == value,
                            onClick = { minutes = value },
                            label = { Text(text) }
                        )
                    }
                }
            }
        },
        confirmButton = {
            TextButton(
                onClick = {
                    scope.launch {
                        when (val result = onSave(number, label, minutes)) {
                            is SaveResult.Saved -> onDismiss()
                            is SaveResult.Duplicate -> error = "Already trusted for now as ${result.existing.title}."
                            SaveResult.InvalidNumber -> error = "Enter a valid phone number."
                            SaveResult.NotFound -> onDismiss()
                        }
                    }
                }
            ) { Text("Save") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } }
    )
}
