package `in`.hariom.callguard.features.backup

import androidx.compose.runtime.Composable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Backup
import `in`.hariom.callguard.ui.components.FeatureEmptyScreen

@Composable
fun BackupRestoreScreen(onBack: () -> Unit) {
    FeatureEmptyScreen(
        title = "Backup & Restore",
        icon = Icons.Filled.Backup,
        emptyTitle = "Backup is not available yet",
        emptyDescription = "Local backup and restore is planned. It will use the Android " +
            "file picker, so no broad storage permission will be needed.",
        onBack = onBack
    )
}
