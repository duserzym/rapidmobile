package edu.umn.irm.rapidcompanion.ui

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.QrCodeScanner
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.VisibilityOff
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import edu.umn.irm.rapidcompanion.StationUiState
import edu.umn.irm.rapidcompanion.protocol.PairingLink
import edu.umn.irm.rapidcompanion.session.CompanionSession
import edu.umn.irm.rapidcompanion.ui.theme.RapidStatus
import edu.umn.irm.rapidcompanion.ui.theme.RapidTheme

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ConnectionSheet(
    uiState: StationUiState,
    sessionState: CompanionSession.State,
    onAddressChange: (String) -> Unit,
    onPairingKeyChange: (String) -> Unit,
    onPairingLinkScanned: (PairingLink) -> Unit,
    onConnect: () -> Unit,
    onDisconnect: () -> Unit,
    onStartDemo: () -> Unit,
    onDismiss: () -> Unit,
) {
    val context = LocalContext.current
    val tokens = RapidTheme.tokens
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val hasCamera = remember(context) {
        context.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)
    }

    var showScanner by remember { mutableStateOf(false) }
    var cameraIssue by remember { mutableStateOf<String?>(null) }
    var showKeyPlaintext by remember { mutableStateOf(false) }

    val cameraPermissionLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestPermission(),
    ) { granted ->
        if (granted) {
            cameraIssue = null
            showScanner = true
        } else {
            cameraIssue = "Camera access is off. Enter the address and pairing key instead."
        }
    }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = MaterialTheme.colorScheme.surface,
        contentColor = tokens.ink,
    ) {
        Column(
            verticalArrangement = Arrangement.spacedBy(14.dp),
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .navigationBarsPadding()
                .padding(horizontal = 20.dp, vertical = 8.dp),
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
                modifier = Modifier.fillMaxWidth(),
            ) {
                Text(
                    text = "Station Connection",
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.SemiBold,
                    color = if (tokens.isDark) tokens.ink else tokens.maroon,
                    modifier = Modifier.semantics { heading() },
                )
                TextButton(onClick = onDismiss) {
                    Text("Done")
                }
            }

            if (hasCamera) {
                FilledTonalButton(
                    onClick = {
                        cameraIssue = null
                        val permission = ContextCompat.checkSelfPermission(
                            context,
                            Manifest.permission.CAMERA,
                        )
                        if (permission == PackageManager.PERMISSION_GRANTED) {
                            showScanner = true
                        } else {
                            cameraPermissionLauncher.launch(Manifest.permission.CAMERA)
                        }
                    },
                    colors = ButtonDefaults.filledTonalButtonColors(
                        containerColor = MaterialTheme.colorScheme.primaryContainer,
                        contentColor = MaterialTheme.colorScheme.onPrimaryContainer,
                    ),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Icon(
                        imageVector = Icons.Filled.QrCodeScanner,
                        contentDescription = null,
                        modifier = Modifier.size(18.dp),
                    )
                    Spacer(modifier = Modifier.width(8.dp))
                    Text("Scan Pairing Code")
                }
                cameraIssue?.let { issue ->
                    RapidStatusChip(
                        status = RapidStatus.WARNING,
                        detail = issue,
                    )
                }
            }

            OutlinedTextField(
                value = uiState.stationAddress,
                onValueChange = onAddressChange,
                label = { Text("Station WebSocket address") },
                placeholder = { Text("wss://station.example.org/rapid/v1") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(
                    keyboardType = KeyboardType.Uri,
                    imeAction = ImeAction.Next,
                    autoCorrectEnabled = false,
                ),
                modifier = Modifier.fillMaxWidth(),
            )

            OutlinedTextField(
                value = uiState.pairingKey,
                onValueChange = onPairingKeyChange,
                label = { Text("Pairing key") },
                singleLine = true,
                visualTransformation = if (showKeyPlaintext) {
                    VisualTransformation.None
                } else {
                    PasswordVisualTransformation()
                },
                trailingIcon = {
                    IconButton(onClick = { showKeyPlaintext = !showKeyPlaintext }) {
                        Icon(
                            imageVector = if (showKeyPlaintext) {
                                Icons.Filled.VisibilityOff
                            } else {
                                Icons.Filled.Visibility
                            },
                            contentDescription = if (showKeyPlaintext) {
                                "Hide pairing key"
                            } else {
                                "Show pairing key"
                            },
                        )
                    }
                },
                keyboardOptions = KeyboardOptions(
                    keyboardType = KeyboardType.Password,
                    imeAction = ImeAction.Done,
                    autoCorrectEnabled = false,
                ),
                keyboardActions = KeyboardActions(
                    onDone = {
                        if (uiState.stationAddress.isNotBlank() &&
                            uiState.pairingKey.isNotBlank() &&
                            sessionState.link != CompanionSession.Link.CONNECTING
                        ) {
                            onConnect()
                        }
                    },
                ),
                modifier = Modifier.fillMaxWidth(),
            )

            Text(
                text = "Scan the code or copy the key from File \u2192 Mobile Companion \u2192 Start sharing / Pair device on the RAPID desktop.",
                style = MaterialTheme.typography.bodySmall,
                color = tokens.muted,
            )

            val issue = uiState.pairingIssue ?: sessionState.issue
            if (issue != null) {
                RapidStatusChip(
                    status = RapidStatus.ERROR,
                    detail = issue,
                )
            }

            if (sessionState.link == CompanionSession.Link.CONNECTING) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                    modifier = Modifier.padding(vertical = 4.dp),
                ) {
                    CircularProgressIndicator(
                        color = tokens.tint,
                        modifier = Modifier.size(20.dp),
                        strokeWidth = 2.5.dp,
                    )
                    Text(
                        text = "Connecting",
                        style = MaterialTheme.typography.bodyMedium,
                        color = tokens.ink,
                    )
                }
            } else {
                Button(
                    onClick = onConnect,
                    enabled = uiState.stationAddress.isNotBlank() && uiState.pairingKey.isNotBlank(),
                    colors = ButtonDefaults.buttonColors(
                        containerColor = tokens.maroon,
                        contentColor = Color.White,
                    ),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text("Connect")
                }
            }

            if (sessionState.link != CompanionSession.Link.OFFLINE) {
                val errorStyle = tokens.statusStyle(RapidStatus.ERROR)
                OutlinedButton(
                    onClick = onDisconnect,
                    border = BorderStroke(1.dp, errorStyle.border),
                    colors = ButtonDefaults.outlinedButtonColors(
                        containerColor = errorStyle.background,
                        contentColor = errorStyle.foreground,
                    ),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text("Disconnect")
                }
            }

            HorizontalDivider(color = tokens.outline)

            OutlinedButton(
                onClick = onStartDemo,
                border = BorderStroke(1.dp, tokens.outline),
                colors = ButtonDefaults.outlinedButtonColors(
                    containerColor = tokens.surfaceStrong,
                    contentColor = tokens.ink,
                ),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Text("Demo Mode")
            }

            Spacer(modifier = Modifier.height(8.dp))
        }
    }

    if (showScanner) {
        PairingScannerDialog(
            onLinkScanned = { link ->
                showScanner = false
                onPairingLinkScanned(link)
            },
            onDismiss = { showScanner = false },
        )
    }
}
