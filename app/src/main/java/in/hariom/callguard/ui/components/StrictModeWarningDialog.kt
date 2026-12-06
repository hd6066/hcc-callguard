package `in`.hariom.callguard.ui.components

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable

@Composable
fun StrictModeWarningDialog(onConfirm: () -> Unit, onDismiss: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        icon = { Icon(Icons.Filled.Lock, contentDescription = null) },
        title = { Text("Enable Strict mode?") },
        text = {
            Text(
                "Strict mode is designed to block every caller that is not saved in your " +
                    "contacts or marked as trusted. That can include doctors, delivery staff, " +
                    "banks and family members calling from new numbers. " +
                    "Only continue if you accept this."
            )
        },
        confirmButton = { TextButton(onClick = onConfirm) { Text("Enable Strict") } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } }
    )
}
