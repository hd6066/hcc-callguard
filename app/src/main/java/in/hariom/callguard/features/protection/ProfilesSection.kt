package `in`.hariom.callguard.features.protection

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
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
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.hariom.callguard.domain.model.ProfileSaveResult
import `in`.hariom.callguard.domain.model.ProtectionMode
import `in`.hariom.callguard.domain.model.ProtectionProfile
import `in`.hariom.callguard.ui.components.PremiumCard
import `in`.hariom.callguard.ui.components.SectionHeader
import kotlinx.coroutines.launch

private fun ProtectionProfile.summary(): String =
    if (mode == ProtectionMode.STRICT) {
        "Strict mode"
    } else {
        buildString {
            append("Smart mode")
            append(if (rules.blacklistEnabled) ", blacklist on" else ", blacklist off")
            append(if (rules.whitelistEnabled) ", whitelist on" else ", whitelist off")
            if (rules.blockUnknownCallers) append(", unknown callers blocked")
        }
    }

@Composable
fun ProfilesSection(
    onApplyMode: (ProtectionMode) -> Unit,
    viewModel: ProfilesViewModel = hiltViewModel()
) {
    val profiles by viewModel.all.collectAsStateWithLifecycle()
    var saving by remember { mutableStateOf(false) }
    var deleting by remember { mutableStateOf<ProtectionProfile?>(null) }

    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        SectionHeader("Profiles")
        PremiumCard {
            Column(
                modifier = Modifier.padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                if (profiles.isEmpty()) {
                    Text(
                        text = "No profiles yet. Save your current mode and rules to reuse " +
                            "them later.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                profiles.forEach { profile ->
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(profile.name, style = MaterialTheme.typography.titleMedium)
                            Text(
                                text = profile.summary(),
                                style = MaterialTheme.typography.bodyMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                        TextButton(onClick = { viewModel.apply(profile, onApplyMode) }) {
                            Text("Apply")
                        }
                        IconButton(onClick = { deleting = profile }) {
                            Icon(Icons.Filled.Delete, contentDescription = "Delete ${profile.name}")
                        }
                    }
                }
                OutlinedButton(onClick = { saving = true }, modifier = Modifier.fillMaxWidth()) {
                    Text("Save current settings as profile")
                }
            }
        }
    }

    if (saving) {
        SaveProfileDialog(
            onSave = { name -> viewModel.saveCurrent(name) },
            onDismiss = { saving = false }
        )
    }

    deleting?.let { profile ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Text("Delete profile?") },
            text = { Text("\"${profile.name}\" will be deleted. Your current rules are not changed.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        viewModel.delete(profile.id)
                        deleting = null
                    }
                ) { Text("Delete") }
            },
            dismissButton = { TextButton(onClick = { deleting = null }) { Text("Cancel") } }
        )
    }
}

@Composable
private fun SaveProfileDialog(
    onSave: suspend (String) -> ProfileSaveResult,
    onDismiss: () -> Unit
) {
    val scope = rememberCoroutineScope()
    var name by remember { mutableStateOf("") }
    var error by remember { mutableStateOf<String?>(null) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Save profile") },
        text = {
            OutlinedTextField(
                value = name,
                onValueChange = {
                    name = it
                    error = null
                },
                label = { Text("Profile name") },
                singleLine = true,
                isError = error != null,
                supportingText = error?.let { message -> { Text(message) } }
            )
        },
        confirmButton = {
            TextButton(
                onClick = {
                    scope.launch {
                        when (onSave(name)) {
                            is ProfileSaveResult.Saved -> onDismiss()
                            ProfileSaveResult.BlankName -> error = "Enter a name."
                            ProfileSaveResult.DuplicateName -> error = "A profile with this name exists."
                        }
                    }
                }
            ) { Text("Save") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } }
    )
}
