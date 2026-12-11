package edu.umn.irm.rapidcompanion.ui.theme

import android.os.Build
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext

// UMN IRM maroon & gold fallback palette, paired with instrument-room dark surfaces
private val MaroonPrimaryDark = Color(0xFFFFB3BC)
private val MaroonOnPrimaryDark = Color(0xFF5F0014)
private val MaroonContainerDark = Color(0xFF7A0019)
private val MaroonOnContainerDark = Color(0xFFFFD9DD)

private val GoldSecondaryDark = Color(0xFFFFCC33)
private val GoldOnSecondaryDark = Color(0xFF3E2E00)
private val GoldContainerDark = Color(0xFF594300)
private val GoldOnContainerDark = Color(0xFFFFE08A)

private val MintTertiaryDark = Color(0xFF73F2B8)
private val MintOnTertiaryDark = Color(0xFF003823)
private val MintContainerDark = Color(0xFF005235)
private val MintOnContainerDark = Color(0xFFB5FFE0)

private val RapidDarkColorScheme = darkColorScheme(
    primary = MaroonPrimaryDark,
    onPrimary = MaroonOnPrimaryDark,
    primaryContainer = MaroonContainerDark,
    onPrimaryContainer = MaroonOnContainerDark,
    secondary = GoldSecondaryDark,
    onSecondary = GoldOnSecondaryDark,
    secondaryContainer = GoldContainerDark,
    onSecondaryContainer = GoldOnContainerDark,
    tertiary = MintTertiaryDark,
    onTertiary = MintOnTertiaryDark,
    tertiaryContainer = MintContainerDark,
    onTertiaryContainer = MintOnContainerDark,
    background = Color(0xFF120C0E),
    onBackground = Color(0xFFF3E7E9),
    surface = Color(0xFF171012),
    onSurface = Color(0xFFF3E7E9),
    surfaceVariant = Color(0xFF281D20),
    onSurfaceVariant = Color(0xFFD5C2C5),
    surfaceContainerLowest = Color(0xFF0E080A),
    surfaceContainerLow = Color(0xFF1D1417),
    surfaceContainer = Color(0xFF22181B),
    surfaceContainerHigh = Color(0xFF2C2024),
    surfaceContainerHighest = Color(0xFF37292D),
    outline = Color(0xFF9E8B8E),
    outlineVariant = Color(0xFF4B3A3E),
    error = Color(0xFFFFB4AB),
    onError = Color(0xFF690005),
    errorContainer = Color(0xFF93000A),
    onErrorContainer = Color(0xFFFFDAD6),
)

private val RapidLightColorScheme = lightColorScheme(
    primary = Color(0xFF7A0019),
    onPrimary = Color(0xFFFFFFFF),
    primaryContainer = Color(0xFFFFD9DD),
    onPrimaryContainer = Color(0xFF3B000A),
    secondary = Color(0xFF755B00),
    onSecondary = Color(0xFFFFFFFF),
    secondaryContainer = Color(0xFFFFE08A),
    onSecondaryContainer = Color(0xFF241A00),
    tertiary = Color(0xFF006C47),
    onTertiary = Color(0xFFFFFFFF),
    tertiaryContainer = Color(0xFF8FF8C4),
    onTertiaryContainer = Color(0xFF002113),
    background = Color(0xFFFFF8F8),
    onBackground = Color(0xFF22191A),
    surface = Color(0xFFFFF8F8),
    onSurface = Color(0xFF22191A),
    surfaceVariant = Color(0xFFF4DDE0),
    onSurfaceVariant = Color(0xFF524345),
    outline = Color(0xFF857375),
    outlineVariant = Color(0xFFD7C1C4),
)

@Immutable
data class RapidLabColors(
    val liveMint: Color,
    val warningAmber: Color,
    val specimenGold: Color,
    val trayBlue: Color,
    val coilGreen: Color,
    val cardBorder: Color,
)

private val DarkLabColors = RapidLabColors(
    liveMint = Color(0xFF73F2B8),
    warningAmber = Color(0xFFFFA53B),
    specimenGold = Color(0xFFFFCC33),
    trayBlue = Color(0xFF5898FF),
    coilGreen = Color(0xFF52D17A),
    cardBorder = Color(0x26FFFFFF),
)

private val LightLabColors = RapidLabColors(
    liveMint = Color(0xFF007A4F),
    warningAmber = Color(0xFFB85C00),
    specimenGold = Color(0xFF9A6F00),
    trayBlue = Color(0xFF1F63C6),
    coilGreen = Color(0xFF1F7D40),
    cardBorder = Color(0x24000000),
)

val LocalRapidLabColors = staticCompositionLocalOf { DarkLabColors }

@Composable
fun RapidCompanionTheme(
    darkTheme: Boolean = true,
    dynamicColor: Boolean = true,
    content: @Composable () -> Unit,
) {
    val context = LocalContext.current
    val colorScheme = when {
        dynamicColor && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> {
            if (darkTheme) dynamicDarkColorScheme(context) else dynamicLightColorScheme(context)
        }

        darkTheme -> RapidDarkColorScheme
        else -> RapidLightColorScheme
    }
    val labColors = if (darkTheme) DarkLabColors else LightLabColors

    CompositionLocalProvider(LocalRapidLabColors provides labColors) {
        MaterialTheme(
            colorScheme = colorScheme,
            content = content,
        )
    }
}
