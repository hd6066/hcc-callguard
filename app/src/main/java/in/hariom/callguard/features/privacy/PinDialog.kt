package `in`.hariom.callguard.features.privacy

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import `in`.hariom.callguard.domain.security.PinPolicy
import kotlinx.coroutines.launch

/**
 * Asks for one or more PINs. [onSubmit] gets the entered values and returns a message to show,
 * or null when it worked. The entered digits are kept only in this dialog's memory.
 */
@Composable
fun PinDialog(
    title: String,
    fieldLabels: List<String>,
    confirmLabel: String,
    hint: String? = null,
    onSubmit: suspend (List<String>) -> String?,
    onDismiss: () -> Unit
) {
    val scope = rememberCoroutineScope()
    val values = remember { mutableStateListOf<String>().apply { repeat(fieldLabels.size) { add("") } } }
    var error by remember { mutableStateOf<String?>(null) }
    var working by remember { mutableStateOf(false) }

    AlertDialog(
        onDismissRequest = { if (!working) onDismiss() },
        title = { Text(title) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                if (hint != null) {
                    Text(hint, style = MaterialTheme.typography.bodyMedium)
                }
                fieldLabels.forEachIndexed { index, label ->
                    OutlinedTextField(
                        value = values[index],
                        onValueChange = {
                            values[index] = it.filter { c -> c in '0'..'9' }.take(PinPolicy.MAX_LENGTH)
                            error = null
                        },
                        label = { Text(label) },
                        singleLine = true,
                        visualTransformation = PasswordVisualTransformation(),
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword),
                        modifier = Modifier.fillMaxWidth()
                    )
                }
                error?.let { Text(it, color = MaterialTheme.colorScheme.error) }
            }
        },
        confirmButton = {
            TextButton(
                enabled = !working && values.all { it.length >= PinPolicy.MIN_LENGTH },
                onClick = {
                    working = true
                    scope.launch {
                        val problem = onSubmit(values.toList())
                        working = false
                        if (problem == null) onDismiss() else error = problem
                    }
                }
            ) { Text(confirmLabel) }
        },
        dismissButton = { TextButton(onClick = onDismiss, enabled = !working) { Text("Cancel") } }
    )
}
