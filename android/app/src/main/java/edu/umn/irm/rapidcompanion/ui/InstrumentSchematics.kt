package edu.umn.irm.rapidcompanion.ui

import android.animation.ValueAnimator
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import edu.umn.irm.rapidcompanion.protocol.InstrumentTelemetry
import edu.umn.irm.rapidcompanion.protocol.SourceCup
import edu.umn.irm.rapidcompanion.ui.theme.LocalRapidLabColors
import kotlinx.coroutines.delay

private val AF_TREATMENT_PREFIXES = listOf("AF", "ARM", "ATAF", "UAF", "RR")
private val SIMULATED_LIFT_BY_PHASE = mapOf(
    "loading" to 0.12f,
    "positioning" to 0.74f,
    "treating" to 0.62f,
    "measuring" to 0.88f,
    "returning" to 0.12f,
)

@Composable
fun InstrumentCutaway(
    motion: InstrumentTelemetry.Motion,
    phase: String,
    treatment: String,
    simulated: Boolean,
    calibration: InstrumentTelemetry.AFCalibration?,
    modifier: Modifier = Modifier,
) {
    val labColors = LocalRapidLabColors.current
    val onSurface = MaterialTheme.colorScheme.onSurface
    val onSurfaceVariant = MaterialTheme.colorScheme.onSurfaceVariant
    val animatorsEnabled = remember { ValueAnimator.areAnimatorsEnabled() }

    val targetSpecimen: Float? = remember(motion.liftFraction, simulated, phase) {
        motion.liftFraction?.toFloat()?.coerceIn(0f, 1f)
            ?: if (simulated) SIMULATED_LIFT_BY_PHASE[phase] else null
    }
    val targetStageX = (motion.trayXy?.getOrNull(0)?.toFloat() ?: 0f).coerceIn(-1f, 1f)
    val targetStageY = (motion.trayXy?.getOrNull(1)?.toFloat() ?: 0f).coerceIn(-1f, 1f)

    val animSpec = if (animatorsEnabled) tween<Float>(durationMillis = 240) else snap()
    val animatedSpecimen by animateFloatAsState(
        targetValue = targetSpecimen ?: 0f,
        animationSpec = animSpec,
        label = "specimenLift",
    )
    val animatedStageX by animateFloatAsState(
        targetValue = targetStageX,
        animationSpec = animSpec,
        label = "stageX",
    )
    val animatedStageY by animateFloatAsState(
        targetValue = targetStageY,
        animationSpec = animSpec,
        label = "stageY",
    )

    val afActive = calibration?.state == "sweeping" || (
        phase == "treating" && AF_TREATMENT_PREFIXES.any { prefix ->
            treatment.uppercase().startsWith(prefix)
        }
        )
    val squidActive = phase == "measuring"
    val phaseLabel = phase.replace('_', ' ').replaceFirstChar { it.uppercase() }

    Box(
        modifier = modifier
            .height(132.dp)
            .clearAndSetSemantics {
                contentDescription =
                    "Instrument cutaway. Turn motor, sample tray, susceptibility coil, AF coils, SQUID sensors. Current phase: $phaseLabel."
            },
    ) {
        Canvas(modifier = Modifier.fillMaxSize()) {
            val topY = 21.dp.toPx()
            val bottomMargin = 12.dp.toPx()
            val travel = (size.height - topY - bottomMargin).coerceAtLeast(1f)
            val centerX = 32.dp.toPx()

            // Vertical guide column
            val tubeWidth = 16.dp.toPx()
            drawRoundRect(
                color = onSurface.copy(alpha = 0.10f),
                topLeft = Offset(centerX - tubeWidth / 2f, topY - 4.dp.toPx()),
                size = Size(tubeWidth, travel + 8.dp.toPx()),
                cornerRadius = CornerRadius(tubeWidth / 2f, tubeWidth / 2f),
            )

            // Sample tray / chain bar
            val trayWidth = 52.dp.toPx()
            val trayHeight = 8.dp.toPx()
            val trayCenterX = centerX + animatedStageX * 6.dp.toPx()
            val trayCenterY = topY + travel * 0.12f + animatedStageY * 2.dp.toPx()
            drawRoundRect(
                color = labColors.trayBlue.copy(alpha = 0.55f),
                topLeft = Offset(trayCenterX - trayWidth / 2f, trayCenterY - trayHeight / 2f),
                size = Size(trayWidth, trayHeight),
                cornerRadius = CornerRadius(3.dp.toPx(), 3.dp.toPx()),
            )

            // Susceptibility coil
            val suscWidth = 34.dp.toPx()
            val suscHeight = 8.dp.toPx()
            val suscCenterY = topY + travel * 0.38f
            drawRoundRect(
                color = labColors.coilGreen.copy(alpha = 0.65f),
                topLeft = Offset(centerX - suscWidth / 2f, suscCenterY - suscHeight / 2f),
                size = Size(suscWidth, suscHeight),
                cornerRadius = CornerRadius(2.dp.toPx(), 2.dp.toPx()),
                style = Stroke(width = 2.dp.toPx()),
            )

            // AF coils
            val afWidth = 43.dp.toPx()
            val afHeight = 11.dp.toPx()
            val afCenterY = topY + travel * 0.62f
            drawRoundRect(
                color = labColors.warningAmber.copy(alpha = if (afActive) 1f else 0.5f),
                topLeft = Offset(centerX - afWidth / 2f, afCenterY - afHeight / 2f),
                size = Size(afWidth, afHeight),
                cornerRadius = CornerRadius(3.dp.toPx(), 3.dp.toPx()),
                style = Stroke(width = 3.dp.toPx()),
            )

            // SQUID X / Y / Z coils
            val squidCenterY = topY + travel * 0.88f
            val ovalW = 11.dp.toPx()
            val ovalH = 7.dp.toPx()
            val ovalGap = 3.dp.toPx()
            val totalSquidW = ovalW * 3f + ovalGap * 2f
            val squidStartX = centerX - totalSquidW / 2f
            val squidColor = labColors.liveMint.copy(alpha = if (squidActive) 1f else 0.6f)
            for (index in 0 until 3) {
                val left = squidStartX + index * (ovalW + ovalGap)
                drawOval(
                    color = squidColor,
                    topLeft = Offset(left, squidCenterY - ovalH / 2f),
                    size = Size(ovalW, ovalH),
                    style = Stroke(width = 1.5.dp.toPx()),
                )
            }

            // Specimen lift rod and cup
            if (targetSpecimen != null) {
                val specimenY = topY + travel * animatedSpecimen
                val rodStartY = 12.dp.toPx()
                drawLine(
                    color = labColors.specimenGold.copy(alpha = 0.85f),
                    start = Offset(centerX, rodStartY),
                    end = Offset(centerX, specimenY),
                    strokeWidth = 2.dp.toPx(),
                )
                val cupW = 8.dp.toPx()
                val cupH = 6.dp.toPx()
                drawRoundRect(
                    color = labColors.specimenGold,
                    topLeft = Offset(centerX - cupW / 2f, specimenY - cupH / 2f),
                    size = Size(cupW, cupH),
                    cornerRadius = CornerRadius(1.5.dp.toPx(), 1.5.dp.toPx()),
                )
            }

            // Turn motor housing and pointer
            val motorW = 20.dp.toPx()
            val motorH = 15.dp.toPx()
            val motorCenter = Offset(centerX, 12.dp.toPx())
            drawRoundRect(
                color = onSurface.copy(alpha = 0.18f),
                topLeft = Offset(motorCenter.x - motorW / 2f, motorCenter.y - motorH / 2f),
                size = Size(motorW, motorH),
                cornerRadius = CornerRadius(4.dp.toPx(), 4.dp.toPx()),
            )
            drawCircle(
                color = onSurface.copy(alpha = 0.8f),
                radius = 5.dp.toPx(),
                center = motorCenter,
                style = Stroke(width = 1.dp.toPx()),
            )
            val turnDegrees = motion.turnDegrees?.toFloat()
            if (turnDegrees != null) {
                rotate(degrees = turnDegrees, pivot = motorCenter) {
                    drawLine(
                        color = onSurface,
                        start = motorCenter,
                        end = Offset(motorCenter.x, motorCenter.y - 4.dp.toPx()),
                        strokeWidth = 1.2.dp.toPx(),
                    )
                }
            }
        }

        // Aligned schematic captions beside the cutaway
        CutawayCaptions(
            trayLabel = if (motion.trayMode == "xy") "XY tray" else "Sample chain",
            afTint = if (afActive) labColors.warningAmber else onSurfaceVariant,
            squidTint = if (squidActive) labColors.liveMint else onSurfaceVariant,
            defaultTint = onSurfaceVariant,
            modifier = Modifier
                .fillMaxSize()
                .padding(start = 64.dp),
        )
    }
}

@Composable
private fun CutawayCaptions(
    trayLabel: String,
    afTint: Color,
    squidTint: Color,
    defaultTint: Color,
    modifier: Modifier = Modifier,
) {
    val style = MaterialTheme.typography.labelSmall
    Layout(
        modifier = modifier,
        content = {
            Text("Turn motor", style = style, color = defaultTint, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(trayLabel, style = style, color = defaultTint, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text("Susceptibility coil", style = style, color = defaultTint, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text("AF coils", style = style, color = afTint, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text("SQUID X / Y / Z", style = style, color = squidTint, maxLines = 1, overflow = TextOverflow.Ellipsis)
        },
    ) { measurables, constraints ->
        val childConstraints = constraints.copy(minWidth = 0, minHeight = 0)
        val placeables = measurables.map { it.measure(childConstraints) }
        val height = constraints.maxHeight
        val topY = 21.dp.toPx()
        val bottomMargin = 12.dp.toPx()
        val travel = (height - topY - bottomMargin).coerceAtLeast(1f)
        val centers = listOf(
            12.dp.toPx(),
            topY + travel * 0.12f,
            topY + travel * 0.38f,
            topY + travel * 0.62f,
            topY + travel * 0.88f,
        )
        layout(constraints.maxWidth, height) {
            placeables.forEachIndexed { index, placeable ->
                val y = (centers[index] - placeable.height / 2f).toInt()
                    .coerceIn(0, (height - placeable.height).coerceAtLeast(0))
                placeable.placeRelative(0, y)
            }
        }
    }
}

@Composable
fun CupInset(
    cup: SourceCup?,
    phase: String,
    xy: Boolean,
    clearance: Int,
    modifier: Modifier = Modifier,
) {
    val labColors = LocalRapidLabColors.current
    val onSurface = MaterialTheme.colorScheme.onSurface
    val onSurfaceVariant = MaterialTheme.colorScheme.onSurfaceVariant
    val animatorsEnabled = remember { ValueAnimator.areAnimatorsEnabled() }
    val pulseProgress = remember { Animatable(0f) }

    LaunchedEffect(cup?.number, phase == "measuring") {
        pulseProgress.snapTo(0f)
        if (cup != null && animatorsEnabled) {
            delay(40L)
            pulseProgress.animateTo(
                targetValue = 1f,
                animationSpec = tween(durationMillis = 650, easing = FastOutSlowInEasing),
            )
        }
    }

    val accessibilityLabel = if (cup != null) {
        "Source cup ${cup.number}, ${cup.specimen}"
    } else {
        "No active queue cup"
    }

    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        modifier = modifier
            .background(
                color = onSurface.copy(alpha = 0.07f),
                shape = RoundedCornerShape(10.dp),
            )
            .padding(vertical = 8.dp, horizontal = 6.dp)
            .clearAndSetSemantics { contentDescription = accessibilityLabel },
    ) {
        Text(
            text = if (cup != null) "Cup ${cup.number}" else "Cup \u2014",
            style = MaterialTheme.typography.labelSmall,
            fontWeight = FontWeight.Bold,
            color = if (cup == null) onSurfaceVariant else labColors.specimenGold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        Spacer(modifier = Modifier.height(5.dp))
        Canvas(
            modifier = Modifier
                .fillMaxWidth()
                .height(70.dp),
        ) {
            fun slotCenter(slot: Int): Offset {
                val row = (slot - 1) / 10
                val col = (slot - 1) % 10
                val x = (col + 0.5f + if (row % 2 == 0) 0f else 0.5f) * size.width / 10.5f
                val y = (row + 0.5f) * size.height / 10f
                return Offset(x, y)
            }

            if (xy) {
                val dotRadius = 1.45.dp.toPx()
                for (slot in 1..100) {
                    val point = slotCenter(slot)
                    if (slot == clearance) {
                        drawCircle(
                            color = onSurfaceVariant,
                            radius = dotRadius,
                            center = point,
                            style = Stroke(width = 0.7.dp.toPx()),
                        )
                    } else {
                        drawCircle(
                            color = onSurface.copy(alpha = 0.38f),
                            radius = dotRadius,
                            center = point,
                        )
                    }
                }
            } else {
                val midY = size.height / 2f
                val inset = 8.dp.toPx()
                drawLine(
                    color = onSurfaceVariant,
                    start = Offset(inset, midY),
                    end = Offset(size.width - inset, midY),
                    strokeWidth = 1.dp.toPx(),
                )
                for (link in 0 until 5) {
                    val x = inset + (size.width - inset * 2f) * link / 4f
                    drawCircle(
                        color = onSurface.copy(alpha = 0.5f),
                        radius = 2.5.dp.toPx(),
                        center = Offset(x, midY),
                    )
                }
            }

            if (cup != null && (!xy || cup.number in 1..100)) {
                val center = if (xy) slotCenter(cup.number) else Offset(size.width / 2f, size.height / 2f)
                drawCircle(
                    color = labColors.specimenGold,
                    radius = 2.6.dp.toPx(),
                    center = center,
                )
                val p = pulseProgress.value
                val ringScale = 1f + 0.65f * p
                val ringAlpha = 0.8f * (1f - p)
                if (ringAlpha > 0.01f) {
                    drawCircle(
                        color = labColors.specimenGold.copy(alpha = ringAlpha),
                        radius = 4.5.dp.toPx() * ringScale,
                        center = center,
                        style = Stroke(width = 1.dp.toPx()),
                    )
                }
            }
        }
    }
}
