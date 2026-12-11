package edu.umn.irm.rapidcompanion.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.FiberManualRecord
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Sensors
import androidx.compose.material.icons.filled.Speed
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material.icons.filled.StopCircle
import androidx.compose.material.icons.filled.TrackChanges
import androidx.compose.material.icons.filled.Tune
import androidx.compose.material.icons.filled.Wifi
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.windowsizeclass.WindowSizeClass
import androidx.compose.material3.windowsizeclass.WindowWidthSizeClass
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import edu.umn.irm.rapidcompanion.CommandConfirmation
import edu.umn.irm.rapidcompanion.StationUiState
import edu.umn.irm.rapidcompanion.protocol.InstrumentTelemetry
import edu.umn.irm.rapidcompanion.protocol.PairingLink
import edu.umn.irm.rapidcompanion.protocol.StationSnapshot
import edu.umn.irm.rapidcompanion.protocol.WorkflowCommand
import edu.umn.irm.rapidcompanion.session.CompanionSession
import edu.umn.irm.rapidcompanion.ui.theme.RapidStatus
import edu.umn.irm.rapidcompanion.ui.theme.RapidTheme
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun StationDashboardScreen(
    windowSizeClass: WindowSizeClass,
    uiState: StationUiState,
    sessionState: CompanionSession.State,
    onOpenConnection: () -> Unit,
    onDismissConnection: () -> Unit,
    onAddressChange: (String) -> Unit,
    onPairingKeyChange: (String) -> Unit,
    onPairingLinkScanned: (PairingLink) -> Unit,
    onConnect: () -> Unit,
    onDisconnect: () -> Unit,
    onStartDemo: () -> Unit,
    onPromptCommand: (WorkflowCommand, Int) -> Unit,
    onConfirmCommand: () -> Unit,
    onDismissConfirmation: () -> Unit,
    onRequestBaseline: (WorkflowCommand, Int) -> Unit,
) {
    val tokens = RapidTheme.tokens
    val isWide = windowSizeClass.widthSizeClass != WindowWidthSizeClass.Compact &&
        LocalDensity.current.fontScale < 1.35f
    val horizontalPadding = if (isWide) 32.dp else 16.dp

    val backgroundBrush = Brush.verticalGradient(
        colors = listOf(
            tokens.canvasTop,
            tokens.canvas,
            tokens.canvasBottom,
        ),
    )

    Scaffold(
        containerColor = Color.Transparent,
        topBar = {
            TopAppBar(
                title = {
                    Text(
                        text = "RAPID Companion",
                        color = tokens.ink,
                        fontWeight = FontWeight.SemiBold,
                    )
                },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = Color.Transparent,
                    scrolledContainerColor = tokens.surfaceStrong,
                    actionIconContentColor = tokens.tint,
                ),
                actions = {
                    IconButton(onClick = onOpenConnection) {
                        Icon(
                            imageVector = Icons.Filled.Wifi,
                            contentDescription = "Station connection",
                        )
                    }
                },
            )
        },
        modifier = Modifier
            .fillMaxSize()
            .background(backgroundBrush)
            .drawBehind {
                val span = maxOf(size.width, size.height, 1f)
                drawRect(
                    brush = Brush.radialGradient(
                        colors = listOf(tokens.backdropMaroonGlow, Color.Transparent),
                        center = Offset(size.width * 0.12f, size.height * 0.08f),
                        radius = span * 0.55f,
                    ),
                )
                drawRect(
                    brush = Brush.radialGradient(
                        colors = listOf(tokens.backdropGoldGlow, Color.Transparent),
                        center = Offset(size.width * 0.88f, size.height * 0.10f),
                        radius = span * 0.45f,
                    ),
                )
            },
    ) { innerPadding ->
        Box(
            contentAlignment = Alignment.TopCenter,
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .verticalScroll(rememberScrollState()),
        ) {
            Column(
                verticalArrangement = Arrangement.spacedBy(18.dp),
                modifier = Modifier
                    .widthIn(max = 1040.dp)
                    .fillMaxWidth()
                    .padding(horizontal = horizontalPadding, vertical = 16.dp),
            ) {
                Masthead(sessionState = sessionState)

                val snapshot = sessionState.snapshot
                if (snapshot != null) {
                    RunCard(
                        snapshot = snapshot,
                        link = sessionState.link,
                        receivedAtMillis = sessionState.receivedAtMillis,
                    )

                    if (isWide) {
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(18.dp),
                            verticalAlignment = Alignment.Top,
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(
                                verticalArrangement = Arrangement.spacedBy(18.dp),
                                modifier = Modifier.weight(1.15f),
                            ) {
                                snapshot.instrument?.let { telemetry ->
                                    LiveInstrumentCard(
                                        telemetry = telemetry,
                                        snapshot = snapshot,
                                        sessionState = sessionState,
                                        onRequestBaseline = onRequestBaseline,
                                    )
                                }
                                DiagnosticsCard(snapshot = snapshot)
                            }
                            WorkflowControlsCard(
                                snapshot = snapshot,
                                sessionState = sessionState,
                                onPromptCommand = onPromptCommand,
                                modifier = Modifier.weight(0.85f),
                            )
                        }
                    } else {
                        WorkflowControlsCard(
                            snapshot = snapshot,
                            sessionState = sessionState,
                            onPromptCommand = onPromptCommand,
                        )
                        snapshot.instrument?.let { telemetry ->
                            LiveInstrumentCard(
                                telemetry = telemetry,
                                snapshot = snapshot,
                                sessionState = sessionState,
                                onRequestBaseline = onRequestBaseline,
                            )
                        }
                        DiagnosticsCard(snapshot = snapshot)
                    }
                } else {
                    OfflineCard(
                        sessionState = sessionState,
                        onOpenConnection = onOpenConnection,
                        onDisconnect = onDisconnect,
                        onStartDemo = onStartDemo,
                    )
                }

                Spacer(modifier = Modifier.height(12.dp))
            }
        }
    }

    if (uiState.showingConnection) {
        ConnectionSheet(
            uiState = uiState,
            sessionState = sessionState,
            onAddressChange = onAddressChange,
            onPairingKeyChange = onPairingKeyChange,
            onPairingLinkScanned = onPairingLinkScanned,
            onConnect = onConnect,
            onDisconnect = onDisconnect,
            onStartDemo = onStartDemo,
            onDismiss = onDismissConnection,
        )
    }

    uiState.pendingConfirmation?.let { confirmation ->
        CommandConfirmationDialog(
            confirmation = confirmation,
            onConfirm = onConfirmCommand,
            onDismiss = onDismissConfirmation,
        )
    }
}

@Composable
private fun Masthead(sessionState: CompanionSession.State) {
    val tokens = RapidTheme.tokens
    val snapshot = sessionState.snapshot
    val stationTitle = snapshot?.station?.takeIf { it.isNotBlank() } ?: "RAPID station"
    val linkStatus = linkStatus(sessionState.link)

    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        RapidStatusChip(
            status = linkStatus,
            detail = sessionState.link.title,
            icon = if (sessionState.link == CompanionSession.Link.LIVE) Icons.Filled.Sensors else null,
        )

        Text(
            text = stationTitle,
            style = MaterialTheme.typography.headlineLarge,
            fontWeight = FontWeight.Bold,
            color = if (tokens.isDark) tokens.ink else tokens.maroon,
            modifier = Modifier.semantics { heading() },
        )

        Box(
            modifier = Modifier
                .width(44.dp)
                .height(3.dp)
                .background(tokens.gold, RoundedCornerShape(2.dp)),
        )

        if (snapshot != null) {
            Text(
                text = if (snapshot.mode == "simulation") "No-Comm simulation" else "Hardware mode",
                style = MaterialTheme.typography.bodyMedium,
                color = tokens.muted,
            )
        }
    }
}

@Composable
private fun OfflineCard(
    sessionState: CompanionSession.State,
    onOpenConnection: () -> Unit,
    onDisconnect: () -> Unit,
    onStartDemo: () -> Unit,
) {
    val tokens = RapidTheme.tokens
    DashboardCard {
        CardHeader(title = "Station status", icon = Icons.Filled.GraphicEq)
        if (sessionState.link == CompanionSession.Link.CONNECTING) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                CircularProgressIndicator(
                    color = tokens.tint,
                    modifier = Modifier.size(20.dp),
                    strokeWidth = 2.5.dp,
                )
                Text(
                    text = "Waiting for live station data",
                    style = MaterialTheme.typography.bodyMedium,
                    color = tokens.ink,
                )
            }
            OutlinedButton(
                onClick = onDisconnect,
                border = BorderStroke(1.dp, tokens.outline),
                colors = ButtonDefaults.outlinedButtonColors(
                    containerColor = tokens.surfaceStrong,
                    contentColor = tokens.ink,
                ),
            ) {
                Text("Cancel")
            }
        } else {
            if (sessionState.issue != null) {
                RapidStatusChip(
                    status = RapidStatus.ERROR,
                    detail = sessionState.issue,
                )
            } else {
                Text(
                    text = "Connect to the desktop to view workflow and instrument status.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = tokens.muted,
                )
            }
            Row(
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Button(
                    onClick = onOpenConnection,
                    colors = ButtonDefaults.buttonColors(
                        containerColor = tokens.maroon,
                        contentColor = Color.White,
                    ),
                ) {
                    Text("Connect Station")
                }
                OutlinedButton(
                    onClick = onStartDemo,
                    border = BorderStroke(1.dp, tokens.outline),
                    colors = ButtonDefaults.outlinedButtonColors(
                        containerColor = tokens.surfaceStrong,
                        contentColor = tokens.ink,
                    ),
                ) {
                    Text("Demo Mode")
                }
            }
        }

        sessionState.notice?.let { notice ->
            RapidStatusChip(
                status = if (notice.isError) RapidStatus.WARNING else RapidStatus.READY,
                detail = notice.text,
            )
        }
    }
}

@Composable
private fun RunCard(
    snapshot: StationSnapshot,
    link: CompanionSession.Link,
    receivedAtMillis: Long?,
) {
    val tokens = RapidTheme.tokens
    val phaseText = snapshot.phase.replace('_', ' ').replaceFirstChar { it.uppercase() }
    val status = workflowPhaseStatus(snapshot.phase)
    val phaseColor = tokens.statusStyle(status).foreground
    val phaseDetail = when (snapshot.phase) {
        "returning" -> "RAPID is returning the station to its safe state."
        "saving" -> "RAPID is writing the measurement record."
        "error" -> "Check the RAPID desktop for the error and recovery status."
        else -> null
    }
    val formattedUpdate = remember(receivedAtMillis) {
        receivedAtMillis?.let { millis ->
            val formatter = DateTimeFormatter.ofLocalizedTime(FormatStyle.MEDIUM)
            Instant.ofEpochMilli(millis).atZone(ZoneId.systemDefault()).format(formatter)
        }
    }

    DashboardCard {
        Row(
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.fillMaxWidth(),
        ) {
            CardHeader(
                title = "Workflow",
                icon = Icons.Filled.GraphicEq,
                tint = tokens.muted,
            )
            RapidStatusChip(status = status)
        }
        Text(
            text = phaseText,
            style = MaterialTheme.typography.headlineMedium,
            fontWeight = FontWeight.SemiBold,
            color = phaseColor,
        )
        if (phaseDetail != null) {
            Text(
                text = phaseDetail,
                style = MaterialTheme.typography.bodyMedium,
                color = tokens.muted,
            )
        }
        HorizontalDivider(color = tokens.outline)
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            ValueRow(label = "Sample", value = snapshot.sample)
            ValueRow(label = "Step", value = snapshot.step)
            ValueRow(label = "Treatment", value = snapshot.treatment)
            ValueRow(label = "Elapsed", value = snapshot.elapsed)
        }
        if (link == CompanionSession.Link.LIVE && formattedUpdate != null) {
            Text(
                text = "Updated $formattedUpdate",
                style = MaterialTheme.typography.labelSmall.copy(fontFeatureSettings = "tnum"),
                color = tokens.muted,
            )
        }
    }
}

@Composable
private fun ValueRow(label: String, value: String) {
    val tokens = RapidTheme.tokens
    Row(
        horizontalArrangement = Arrangement.spacedBy(16.dp),
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) {},
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.bodyMedium,
            color = tokens.muted,
            modifier = Modifier.width(96.dp),
        )
        Text(
            text = value.ifBlank { "\u2014" },
            style = MaterialTheme.typography.bodyMedium.copy(fontFeatureSettings = "tnum"),
            fontWeight = FontWeight.Medium,
            color = tokens.ink,
            modifier = Modifier.weight(1f),
        )
    }
}

@Composable
private fun LiveInstrumentCard(
    telemetry: InstrumentTelemetry,
    snapshot: StationSnapshot,
    sessionState: CompanionSession.State,
    onRequestBaseline: (WorkflowCommand, Int) -> Unit,
) {
    val tokens = RapidTheme.tokens
    DashboardCard {
        CardHeader(title = "Instrument mirror", icon = Icons.Filled.GraphicEq)

        BoxWithConstraints(modifier = Modifier.fillMaxWidth()) {
            if (maxWidth >= 260.dp) {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                    verticalAlignment = Alignment.Top,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    InstrumentCutaway(
                        motion = telemetry.motion,
                        phase = snapshot.phase,
                        treatment = snapshot.treatment,
                        simulated = snapshot.mode == "simulation",
                        calibration = telemetry.afCalibration,
                        modifier = Modifier.weight(1f),
                    )
                    CupInset(
                        cup = snapshot.sourceCup,
                        phase = snapshot.phase,
                        xy = telemetry.motion.trayMode == "xy",
                        clearance = telemetry.motion.clearanceSlot,
                        modifier = Modifier.width(94.dp),
                    )
                }
            } else {
                Column(
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    InstrumentCutaway(
                        motion = telemetry.motion,
                        phase = snapshot.phase,
                        treatment = snapshot.treatment,
                        simulated = snapshot.mode == "simulation",
                        calibration = telemetry.afCalibration,
                        modifier = Modifier.fillMaxWidth(),
                    )
                    CupInset(
                        cup = snapshot.sourceCup,
                        phase = snapshot.phase,
                        xy = telemetry.motion.trayMode == "xy",
                        clearance = telemetry.motion.clearanceSlot,
                        modifier = Modifier.width(104.dp),
                    )
                }
            }
        }

        HorizontalDivider(color = tokens.outline)
        SquidReadout(squid = telemetry.squid)
        BaselineSection(
            baseline = telemetry.baseline,
            snapshot = snapshot,
            sessionState = sessionState,
            onRequestBaseline = onRequestBaseline,
        )

        telemetry.afCalibration?.let { calibration ->
            HorizontalDivider(color = tokens.outline)
            AfCalibrationSection(calibration = calibration)
        }
    }
}

@Composable
private fun SquidReadout(squid: InstrumentTelemetry.Squid?) {
    val tokens = RapidTheme.tokens
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Icon(
                imageVector = Icons.Filled.GraphicEq,
                contentDescription = null,
                tint = tokens.tint,
                modifier = Modifier.size(16.dp),
            )
            Text(
                text = "SQUID",
                style = MaterialTheme.typography.titleSmall,
                fontWeight = FontWeight.Bold,
                color = tokens.ink,
            )
        }

        if (squid != null) {
            val tableStyle = MaterialTheme.typography.bodySmall.copy(fontFeatureSettings = "tnum")
            Row(modifier = Modifier.fillMaxWidth()) {
                Text(
                    text = "Axis",
                    style = tableStyle,
                    color = tokens.muted,
                    modifier = Modifier.width(44.dp),
                )
                Text(
                    text = "DVM V",
                    style = tableStyle,
                    color = tokens.muted,
                    modifier = Modifier.weight(1f),
                )
                Text(
                    text = "Moment emu",
                    style = tableStyle,
                    color = tokens.muted,
                    modifier = Modifier.weight(1f),
                )
            }
            val axes = listOf("X", "Y", "Z")
            axes.forEachIndexed { index, axis ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .semantics(mergeDescendants = true) {},
                ) {
                    Text(
                        text = axis,
                        style = tableStyle,
                        fontWeight = FontWeight.Bold,
                        color = tokens.ink,
                        modifier = Modifier.width(44.dp),
                    )
                    Text(
                        text = formatScientific(squid.volts, index),
                        style = tableStyle,
                        color = tokens.ink,
                        modifier = Modifier.weight(1f),
                    )
                    Text(
                        text = formatScientific(squid.momentEmu, index),
                        style = tableStyle,
                        color = tokens.ink,
                        modifier = Modifier.weight(1f),
                    )
                }
            }
            val sourceLabel = squid.source.takeIf { it.isNotBlank() }?.replaceFirstChar { it.uppercase() }
            val chipStatus = when {
                squid.stale -> RapidStatus.WARNING
                squid.simulated -> RapidStatus.SIMULATED
                else -> RapidStatus.READY
            }
            val chipDetail = buildList {
                if (squid.stale) add("Last reading")
                if (sourceLabel != null) add(sourceLabel)
            }.joinToString(" \u00B7 ").ifEmpty { null }
            RapidStatusChip(status = chipStatus, detail = chipDetail)
        } else {
            Text(
                text = "Waiting for SQUID readings",
                style = MaterialTheme.typography.bodySmall,
                color = tokens.muted,
            )
        }
    }
}

@Composable
private fun BaselineSection(
    baseline: InstrumentTelemetry.Baseline,
    snapshot: StationSnapshot,
    sessionState: CompanionSession.State,
    onRequestBaseline: (WorkflowCommand, Int) -> Unit,
) {
    val tokens = RapidTheme.tokens
    val statusText = when (baseline.state) {
        "recording" -> "Recording \u00B7 ${baseline.samples} samples"
        "stopping" -> "Finishing the baseline CSV"
        "saved" -> "Saved ${baseline.samples} samples on the station"
        "error" -> "Baseline logging failed. Check the desktop."
        else -> "Baseline idle"
    }
    val statusLevel = baselineStateStatus(baseline.state)

    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        RapidStatusChip(
            status = statusLevel,
            detail = statusText,
        )

        val baselineAction = snapshot.allowedCommands.firstOrNull { it.isBaseline }
        if (baselineAction != null) {
            OutlinedButton(
                onClick = { onRequestBaseline(baselineAction, snapshot.revision) },
                enabled = !sessionState.commandPending,
                border = BorderStroke(1.dp, tokens.outline),
                colors = ButtonDefaults.outlinedButtonColors(
                    containerColor = tokens.surfaceStrong,
                    contentColor = tokens.ink,
                ),
            ) {
                Icon(
                    imageVector = commandIcon(baselineAction),
                    contentDescription = null,
                    modifier = Modifier.size(18.dp),
                )
                Spacer(modifier = Modifier.width(8.dp))
                Text(baselineAction.title)
            }
        }

        if (sessionState.baselinePending) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                CircularProgressIndicator(
                    color = tokens.tint,
                    modifier = Modifier.size(16.dp),
                    strokeWidth = 2.dp,
                )
                Text(
                    text = "Waiting for station",
                    style = MaterialTheme.typography.labelMedium,
                    color = tokens.muted,
                )
            }
        }

        val notice = sessionState.notice
        if (notice != null && notice.baseline) {
            RapidStatusChip(
                status = if (notice.isError) RapidStatus.ERROR else RapidStatus.READY,
                detail = notice.text,
            )
        }
    }
}

@Composable
private fun AfCalibrationSection(calibration: InstrumentTelemetry.AFCalibration) {
    val tokens = RapidTheme.tokens
    val coil = if (calibration.coil == "axial") "Axial (Z)" else "Transverse"
    val statusText = when (calibration.state) {
        "sweeping" -> "Point ${calibration.point} of ${calibration.total}"
        "stopping" -> "Stopping and verifying field cutoff"
        "recovering" -> "Verifying field cutoff"
        "verified" -> "Safe state verified"
        "review" -> "Curve ready for review at the station"
        "error" -> "Check calibration at the station"
        else -> "Setting up at the station"
    }
    val statusLevel = calibrationStateStatus(calibration.state, calibration.simulated)

    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Icon(
                imageVector = Icons.Filled.TrackChanges,
                contentDescription = null,
                tint = tokens.tint,
                modifier = Modifier.size(16.dp),
            )
            Text(
                text = "AF calibration \u00B7 $coil",
                style = MaterialTheme.typography.titleSmall,
                fontWeight = FontWeight.Bold,
                color = tokens.ink,
            )
        }

        RapidStatusChip(
            status = statusLevel,
            detail = statusText,
        )

        if (calibration.state == "sweeping" && calibration.total > 0) {
            val fraction = (calibration.point.toFloat() / calibration.total.toFloat()).coerceIn(0f, 1f)
            LinearProgressIndicator(
                progress = { fraction },
                color = tokens.tint,
                trackColor = tokens.outline,
                modifier = Modifier.fillMaxWidth(),
            )
        }

        if (calibration.points.isNotEmpty()) {
            val tableStyle = MaterialTheme.typography.bodySmall.copy(fontFeatureSettings = "tnum")
            Row(modifier = Modifier.fillMaxWidth()) {
                Text(
                    text = "Drive V",
                    style = tableStyle,
                    color = tokens.muted,
                    modifier = Modifier.weight(1f),
                )
                Text(
                    text = "Monitor V",
                    style = tableStyle,
                    color = tokens.muted,
                    modifier = Modifier.weight(1f),
                )
                Text(
                    text = "Field mT",
                    style = tableStyle,
                    color = tokens.muted,
                    modifier = Modifier.weight(1f),
                )
            }
            calibration.points.forEach { point ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .semantics(mergeDescendants = true) {},
                ) {
                    Text(
                        text = formatScientific(point, 0),
                        style = tableStyle,
                        color = tokens.ink,
                        modifier = Modifier.weight(1f),
                    )
                    Text(
                        text = formatScientific(point, 1),
                        style = tableStyle,
                        color = tokens.ink,
                        modifier = Modifier.weight(1f),
                    )
                    Text(
                        text = formatScientific(point, 2),
                        style = tableStyle,
                        color = tokens.ink,
                        modifier = Modifier.weight(1f),
                    )
                }
            }
        }
    }
}

@Composable
private fun DiagnosticsCard(snapshot: StationSnapshot) {
    val tokens = RapidTheme.tokens
    DashboardCard {
        CardHeader(title = "Instrument status", icon = Icons.Filled.Speed)
        if (snapshot.diagnostics.isEmpty()) {
            Text(
                text = "Waiting for the desktop diagnostic refresh.",
                style = MaterialTheme.typography.bodyMedium,
                color = tokens.muted,
            )
        } else {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                snapshot.diagnostics.forEach { instrument ->
                    val status = diagnosticStateStatus(instrument.state)
                    val stateDetail = instrument.state.replaceFirstChar { it.uppercase() }
                    Row(
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier
                            .fillMaxWidth()
                            .semantics(mergeDescendants = true) {},
                    ) {
                        Text(
                            text = instrument.name,
                            style = MaterialTheme.typography.bodyMedium,
                            color = tokens.ink,
                            modifier = Modifier
                                .weight(1f)
                                .padding(end = 8.dp),
                        )
                        RapidStatusChip(
                            status = status,
                            detail = stateDetail,
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun WorkflowControlsCard(
    snapshot: StationSnapshot,
    sessionState: CompanionSession.State,
    onPromptCommand: (WorkflowCommand, Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val tokens = RapidTheme.tokens
    val workflowActions = snapshot.allowedCommands.filter { !it.isBaseline }

    DashboardCard(modifier = modifier) {
        CardHeader(title = "Workflow controls", icon = Icons.Filled.Tune)

        if (!snapshot.controlEnabled) {
            Text(
                text = "Enable remote workflow control on the desktop to operate here.",
                style = MaterialTheme.typography.bodyMedium,
                color = tokens.muted,
            )
        } else if (workflowActions.isEmpty()) {
            Text(
                text = "There are currently no available workflow commands.",
                style = MaterialTheme.typography.bodyMedium,
                color = tokens.muted,
            )
        } else {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                workflowActions.forEach { action ->
                    if (action == WorkflowCommand.HALT) {
                        val errorStyle = tokens.statusStyle(RapidStatus.ERROR)
                        OutlinedButton(
                            onClick = { onPromptCommand(action, snapshot.revision) },
                            enabled = !sessionState.commandPending,
                            border = BorderStroke(
                                width = 1.dp,
                                color = if (sessionState.commandPending) {
                                    tokens.outline
                                } else {
                                    errorStyle.border
                                },
                            ),
                            colors = ButtonDefaults.outlinedButtonColors(
                                containerColor = errorStyle.background,
                                contentColor = errorStyle.foreground,
                            ),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Icon(
                                imageVector = commandIcon(action),
                                contentDescription = null,
                                modifier = Modifier.size(18.dp),
                            )
                            Spacer(modifier = Modifier.width(8.dp))
                            Text(action.title)
                        }
                    } else if (action == WorkflowCommand.RESUME) {
                        Button(
                            onClick = { onPromptCommand(action, snapshot.revision) },
                            enabled = !sessionState.commandPending,
                            colors = ButtonDefaults.buttonColors(
                                containerColor = tokens.maroon,
                                contentColor = Color.White,
                            ),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Icon(
                                imageVector = commandIcon(action),
                                contentDescription = null,
                                modifier = Modifier.size(18.dp),
                            )
                            Spacer(modifier = Modifier.width(8.dp))
                            Text(action.title)
                        }
                    } else {
                        OutlinedButton(
                            onClick = { onPromptCommand(action, snapshot.revision) },
                            enabled = !sessionState.commandPending,
                            border = BorderStroke(1.dp, tokens.outline),
                            colors = ButtonDefaults.outlinedButtonColors(
                                containerColor = tokens.surfaceStrong,
                                contentColor = tokens.ink,
                            ),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Icon(
                                imageVector = commandIcon(action),
                                contentDescription = null,
                                modifier = Modifier.size(18.dp),
                            )
                            Spacer(modifier = Modifier.width(8.dp))
                            Text(action.title)
                        }
                    }
                }
            }
        }

        if (sessionState.commandPending && !sessionState.baselinePending) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                CircularProgressIndicator(
                    color = tokens.tint,
                    modifier = Modifier.size(16.dp),
                    strokeWidth = 2.dp,
                )
                Text(
                    text = "Waiting for desktop acknowledgment",
                    style = MaterialTheme.typography.bodySmall,
                    color = tokens.muted,
                )
            }
        }

        val notice = sessionState.notice
        if (notice != null && !notice.baseline) {
            RapidStatusChip(
                status = if (notice.isError) RapidStatus.ERROR else RapidStatus.READY,
                detail = notice.text,
            )
        }
    }
}

@Composable
private fun CommandConfirmationDialog(
    confirmation: CommandConfirmation,
    onConfirm: () -> Unit,
    onDismiss: () -> Unit,
) {
    val tokens = RapidTheme.tokens
    val isHalt = confirmation.action == WorkflowCommand.HALT
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = MaterialTheme.colorScheme.surface,
        titleContentColor = tokens.ink,
        textContentColor = tokens.muted,
        title = { Text("${confirmation.action.title} workflow?") },
        text = {
            Text(
                if (isHalt) {
                    "RAPID will request an orderly halt of the active workflow."
                } else {
                    "This will request ${confirmation.action.rawValue} for the current workflow."
                },
            )
        },
        confirmButton = {
            Button(
                onClick = onConfirm,
                colors = if (isHalt) {
                    ButtonDefaults.buttonColors(
                        containerColor = Color(0xFFB91C1C),
                        contentColor = Color.White,
                    )
                } else {
                    ButtonDefaults.buttonColors(
                        containerColor = tokens.maroon,
                        contentColor = Color.White,
                    )
                },
            ) {
                Text(confirmation.action.title)
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("Cancel")
            }
        },
    )
}

@Composable
private fun DashboardCard(
    modifier: Modifier = Modifier,
    content: @Composable ColumnScope.() -> Unit,
) {
    val tokens = RapidTheme.tokens
    val outerShape = RoundedCornerShape(20.dp)
    val innerShape = RoundedCornerShape(19.dp)
    Surface(
        shape = outerShape,
        color = tokens.surface,
        border = BorderStroke(1.dp, tokens.outline),
        modifier = modifier.fillMaxWidth(),
    ) {
        Column(
            verticalArrangement = Arrangement.spacedBy(12.dp),
            modifier = Modifier
                .fillMaxWidth()
                .padding(1.dp)
                .border(width = 1.dp, color = tokens.border, shape = innerShape)
                .padding(19.dp),
            content = content,
        )
    }
}

@Composable
private fun CardHeader(
    title: String,
    icon: ImageVector,
    tint: Color = if (RapidTheme.tokens.isDark) RapidTheme.tokens.ink else RapidTheme.tokens.maroon,
) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        modifier = Modifier.semantics(mergeDescendants = true) { heading() },
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = tint,
            modifier = Modifier.size(18.dp),
        )
        Text(
            text = title,
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.SemiBold,
            color = tint,
        )
    }
}

@Composable
internal fun RapidStatusChip(
    status: RapidStatus,
    detail: String? = null,
    icon: ImageVector? = null,
    modifier: Modifier = Modifier,
) {
    val style = RapidTheme.tokens.statusStyle(status)
    val trimmed = detail?.trim().orEmpty()
    val label = if (trimmed.isEmpty() || trimmed.equals(status.prefix, ignoreCase = true)) {
        status.prefix
    } else {
        "${status.prefix} \u2014 $trimmed"
    }
    Surface(
        shape = RoundedCornerShape(9.dp),
        color = style.background,
        border = BorderStroke(1.dp, style.border),
        modifier = modifier.semantics(mergeDescendants = true) {},
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(5.dp),
            modifier = Modifier.padding(horizontal = 9.dp, vertical = 4.dp),
        ) {
            if (icon != null) {
                Icon(
                    imageVector = icon,
                    contentDescription = null,
                    tint = style.foreground,
                    modifier = Modifier.size(13.dp),
                )
            }
            Text(
                text = label,
                style = MaterialTheme.typography.labelSmall,
                fontWeight = FontWeight.Bold,
                color = style.foreground,
            )
        }
    }
}

private fun linkStatus(link: CompanionSession.Link): RapidStatus = when (link) {
    CompanionSession.Link.LIVE -> RapidStatus.READY
    CompanionSession.Link.DEMO -> RapidStatus.SIMULATED
    CompanionSession.Link.CONNECTING -> RapidStatus.ACTIVE
    CompanionSession.Link.OFFLINE -> RapidStatus.UNAVAILABLE
}

private fun workflowPhaseStatus(phase: String): RapidStatus = when (phase.lowercase(Locale.US)) {
    "idle", "complete", "ready" -> RapidStatus.READY
    "paused", "halted", "stopping", "recovering" -> RapidStatus.WARNING
    "error", "fault" -> RapidStatus.ERROR
    "unavailable", "offline", "disconnected" -> RapidStatus.UNAVAILABLE
    "simulated" -> RapidStatus.SIMULATED
    else -> RapidStatus.ACTIVE
}

private fun diagnosticStateStatus(state: String): RapidStatus = when (state.lowercase(Locale.US)) {
    "connected", "ready", "ok", "idle", "verified" -> RapidStatus.READY
    "active", "running", "busy", "recording", "sweeping", "measuring" -> RapidStatus.ACTIVE
    "warning", "degraded", "stale", "paused" -> RapidStatus.WARNING
    "fault", "error", "failed" -> RapidStatus.ERROR
    "simulated", "demo" -> RapidStatus.SIMULATED
    else -> RapidStatus.UNAVAILABLE
}

private fun baselineStateStatus(state: String): RapidStatus = when (state.lowercase(Locale.US)) {
    "recording", "stopping" -> RapidStatus.ACTIVE
    "saved", "idle" -> RapidStatus.READY
    "error" -> RapidStatus.ERROR
    else -> RapidStatus.UNAVAILABLE
}

private fun calibrationStateStatus(state: String, simulated: Boolean): RapidStatus =
    when (state.lowercase(Locale.US)) {
        "error" -> RapidStatus.ERROR
        "stopping", "recovering" -> RapidStatus.WARNING
        "verified", "review" -> if (simulated) RapidStatus.SIMULATED else RapidStatus.READY
        else -> if (simulated) RapidStatus.SIMULATED else RapidStatus.ACTIVE
    }

private fun commandIcon(command: WorkflowCommand): ImageVector = when (command) {
    WorkflowCommand.PAUSE -> Icons.Filled.Pause
    WorkflowCommand.RESUME -> Icons.Filled.PlayArrow
    WorkflowCommand.HALT -> Icons.Filled.Stop
    WorkflowCommand.START_BASELINE -> Icons.Filled.FiberManualRecord
    WorkflowCommand.STOP_BASELINE -> Icons.Filled.StopCircle
}

private fun formatScientific(values: List<Double>?, index: Int): String {
    val value = values?.getOrNull(index) ?: return "\u2014"
    if (!value.isFinite()) return "\u2014"
    return String.format(Locale.US, "%.4g", value)
}
