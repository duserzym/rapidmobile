package edu.umn.irm.rapidcompanion.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

/**
 * Semantic status levels shared with the RAPID desktop application (`glass_theme.py`).
 *
 * Each state carries an explicit textual prefix so status never depends on colour alone.
 */
enum class RapidStatus(val prefix: String) {
    READY("READY"),
    ACTIVE("ACTIVE"),
    WARNING("WARNING"),
    ERROR("ERROR"),
    UNAVAILABLE("UNAVAILABLE"),
    SIMULATED("SIMULATED"),
}

@Immutable
data class RapidStatusStyle(
    val foreground: Color,
    val background: Color,
    val border: Color,
)

/**
 * Unified RAPID visual language tokens matching `GlassTokens` and the semantic status palette
 * in `rapid_main/glass_theme.py`.
 *
 * Light appearance is the default and matches the RAPID desktop app verbatim. Dark appearance
 * derives from the same UMN Maroon and Gold hues for dim-lab operation.
 */
@Immutable
data class RapidTokens(
    val isDark: Boolean,
    val maroon: Color,
    val maroonDark: Color,
    val gold: Color,
    val ink: Color,
    val muted: Color,
    val canvas: Color,
    val surface: Color,
    val surfaceStrong: Color,
    val border: Color,
    val outline: Color,
    val statusReady: Color,
    val statusActive: Color,
    val statusWarning: Color,
    val statusError: Color,
    val statusUnavailable: Color,
    val statusSimulated: Color,
    val tint: Color,
    val canvasTop: Color,
    val canvasBottom: Color,
    val backdropMaroonGlow: Color,
    val backdropGoldGlow: Color,
) {
    fun statusStyle(status: RapidStatus): RapidStatusStyle = if (isDark) {
        when (status) {
            RapidStatus.READY -> RapidStatusStyle(
                foreground = statusReady,
                background = Color(0x7314532D),
                border = Color(0x6686EFAC),
            )

            RapidStatus.ACTIVE -> RapidStatusStyle(
                foreground = statusActive,
                background = Color(0x7D713F12),
                border = Color(0x66FDE047),
            )

            RapidStatus.WARNING -> RapidStatusStyle(
                foreground = statusWarning,
                background = Color(0x7D7C2D12),
                border = Color(0x66FDBA74),
            )

            RapidStatus.ERROR -> RapidStatusStyle(
                foreground = statusError,
                background = Color(0x827F1D1D),
                border = Color(0x66FCA5A5),
            )

            RapidStatus.UNAVAILABLE -> RapidStatusStyle(
                foreground = statusUnavailable,
                background = Color(0x827F1D1D),
                border = Color(0x66FCA5A5),
            )

            RapidStatus.SIMULATED -> RapidStatusStyle(
                foreground = statusSimulated,
                background = Color(0x824C1D95),
                border = Color(0x66C4B5FD),
            )
        }
    } else {
        when (status) {
            RapidStatus.READY -> RapidStatusStyle(
                foreground = statusReady,
                background = Color(0xB9DCFCE7),
                border = Color(0x5015803D),
            )

            RapidStatus.ACTIVE -> RapidStatusStyle(
                foreground = statusActive,
                background = Color(0xBEFEF9C3),
                border = Color(0x55CA8A04),
            )

            RapidStatus.WARNING -> RapidStatusStyle(
                foreground = statusWarning,
                background = Color(0xBEFFEDD5),
                border = Color(0x5AB45309),
            )

            RapidStatus.ERROR -> RapidStatusStyle(
                foreground = statusError,
                background = Color(0xC3FEE2E2),
                border = Color(0x5FB91C1C),
            )

            RapidStatus.UNAVAILABLE -> RapidStatusStyle(
                foreground = statusUnavailable,
                background = Color(0xC3FEE2E2),
                border = Color(0x5FB91C1C),
            )

            RapidStatus.SIMULATED -> RapidStatusStyle(
                foreground = statusSimulated,
                background = Color(0xC3EDE9FE),
                border = Color(0x556D28D9),
            )
        }
    }
}

val RapidLightTokens = RapidTokens(
    isDark = false,
    maroon = Color(0xFF7A0219),
    maroonDark = Color(0xFF4C0010),
    gold = Color(0xFFFDB515),
    ink = Color(0xFF261E21),
    muted = Color(0xFF6F6265),
    canvas = Color(0xFFF6EFED),
    surface = Color(0xD6FFFFFF),
    surfaceStrong = Color(0xEBFFFFFF),
    border = Color(0xB2FFFFFF),
    outline = Color(0x387A0219),
    statusReady = Color(0xFF14532D),
    statusActive = Color(0xFF713F12),
    statusWarning = Color(0xFF7C2D12),
    statusError = Color(0xFF7F1D1D),
    statusUnavailable = Color(0xFF7F1D1D),
    statusSimulated = Color(0xFF4C1D95),
    tint = Color(0xFF7A0219),
    canvasTop = Color(0xFFFFFBFA),
    canvasBottom = Color(0xFFEFE6E4),
    backdropMaroonGlow = Color(0x187A0219),
    backdropGoldGlow = Color(0x22FDB515),
)

val RapidDarkTokens = RapidTokens(
    isDark = true,
    maroon = Color(0xFF9A1430),
    maroonDark = Color(0xFF69051A),
    gold = Color(0xFFFDB515),
    ink = Color(0xFFF6EEEF),
    muted = Color(0xFFC4B3B7),
    canvas = Color(0xFF140B0E),
    surface = Color(0xD626181D),
    surfaceStrong = Color(0xEB312026),
    border = Color(0x24FFFFFF),
    outline = Color(0x59B52A44),
    statusReady = Color(0xFF86EFAC),
    statusActive = Color(0xFFFDE047),
    statusWarning = Color(0xFFFDBA74),
    statusError = Color(0xFFFCA5A5),
    statusUnavailable = Color(0xFFFCA5A5),
    statusSimulated = Color(0xFFC4B5FD),
    tint = Color(0xFFFDB515),
    canvasTop = Color(0xFF1F1015),
    canvasBottom = Color(0xFF0D0709),
    backdropMaroonGlow = Color(0x2E7A0219),
    backdropGoldGlow = Color(0x14FDB515),
)

private val RapidLightColorScheme = lightColorScheme(
    primary = RapidLightTokens.maroon,
    onPrimary = Color.White,
    primaryContainer = Color(0xFFF6DFE3),
    onPrimaryContainer = RapidLightTokens.maroonDark,
    secondary = RapidLightTokens.gold,
    onSecondary = RapidLightTokens.ink,
    secondaryContainer = Color(0xFFFEF3C7),
    onSecondaryContainer = RapidLightTokens.statusActive,
    tertiary = RapidLightTokens.statusReady,
    onTertiary = Color.White,
    tertiaryContainer = Color(0xFFDCFCE7),
    onTertiaryContainer = RapidLightTokens.statusReady,
    background = RapidLightTokens.canvas,
    onBackground = RapidLightTokens.ink,
    surface = Color(0xFFFFFBFA),
    onSurface = RapidLightTokens.ink,
    surfaceVariant = Color(0xFFF0E5E3),
    onSurfaceVariant = RapidLightTokens.muted,
    surfaceContainerLowest = Color.White,
    surfaceContainerLow = Color(0xFFFFFBFA),
    surfaceContainer = RapidLightTokens.canvas,
    surfaceContainerHigh = Color(0xFFEFE6E4),
    surfaceContainerHighest = Color(0xFFE6DAD7),
    outline = RapidLightTokens.muted,
    outlineVariant = RapidLightTokens.outline,
    error = RapidLightTokens.statusError,
    onError = Color.White,
    errorContainer = Color(0xFFFEE2E2),
    onErrorContainer = RapidLightTokens.statusError,
)

private val RapidDarkColorScheme = darkColorScheme(
    primary = RapidDarkTokens.gold,
    onPrimary = Color(0xFF261E21),
    primaryContainer = RapidDarkTokens.maroon,
    onPrimaryContainer = Color.White,
    secondary = RapidDarkTokens.gold,
    onSecondary = Color(0xFF261E21),
    secondaryContainer = Color(0xFF4A3508),
    onSecondaryContainer = Color(0xFFFDE68A),
    tertiary = RapidDarkTokens.statusReady,
    onTertiary = Color(0xFF0B2E19),
    tertiaryContainer = Color(0xFF14532D),
    onTertiaryContainer = RapidDarkTokens.statusReady,
    background = RapidDarkTokens.canvas,
    onBackground = RapidDarkTokens.ink,
    surface = Color(0xFF1D1216),
    onSurface = RapidDarkTokens.ink,
    surfaceVariant = Color(0xFF2B1C22),
    onSurfaceVariant = RapidDarkTokens.muted,
    surfaceContainerLowest = Color(0xFF0E0709),
    surfaceContainerLow = Color(0xFF1F1317),
    surfaceContainer = Color(0xFF26181D),
    surfaceContainerHigh = Color(0xFF312026),
    surfaceContainerHighest = Color(0xFF3C2830),
    outline = RapidDarkTokens.muted,
    outlineVariant = RapidDarkTokens.outline,
    error = RapidDarkTokens.statusError,
    onError = Color(0xFF4C0505),
    errorContainer = Color(0xFF7F1D1D),
    onErrorContainer = Color(0xFFFEE2E2),
)

/**
 * Schematic/diagram palette derived from the unified RAPID tokens for instrument cutaway
 * and cup-tray visuals. Kept source-compatible while removing neon mint accents.
 */
@Immutable
data class RapidLabColors(
    val liveMint: Color,
    val warningAmber: Color,
    val specimenGold: Color,
    val trayBlue: Color,
    val coilGreen: Color,
    val cardBorder: Color,
)

private val LightLabColors = RapidLabColors(
    liveMint = RapidLightTokens.statusReady,
    warningAmber = RapidLightTokens.statusWarning,
    specimenGold = Color(0xFF855900),
    trayBlue = Color(0xFF3B5BA9),
    coilGreen = RapidLightTokens.statusReady,
    cardBorder = RapidLightTokens.outline,
)

private val DarkLabColors = RapidLabColors(
    liveMint = RapidDarkTokens.statusReady,
    warningAmber = RapidDarkTokens.statusWarning,
    specimenGold = RapidDarkTokens.gold,
    trayBlue = Color(0xFF7AA2F7),
    coilGreen = RapidDarkTokens.statusReady,
    cardBorder = RapidDarkTokens.outline,
)

val LocalRapidTokens = staticCompositionLocalOf { RapidLightTokens }

val LocalRapidLabColors = staticCompositionLocalOf { LightLabColors }

object RapidTheme {
    val tokens: RapidTokens
        @Composable get() = LocalRapidTokens.current
}

/**
 * Applies the UMN RAPID glass theme. Dynamic colour is intentionally disabled so the brand
 * palette and semantic status colours stay identical to the RAPID desktop app.
 */
@Composable
fun RapidCompanionTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    content: @Composable () -> Unit,
) {
    val tokens = if (darkTheme) RapidDarkTokens else RapidLightTokens
    val colorScheme = if (darkTheme) RapidDarkColorScheme else RapidLightColorScheme
    val labColors = if (darkTheme) DarkLabColors else LightLabColors

    CompositionLocalProvider(
        LocalRapidTokens provides tokens,
        LocalRapidLabColors provides labColors,
    ) {
        MaterialTheme(
            colorScheme = colorScheme,
            content = content,
        )
    }
}
