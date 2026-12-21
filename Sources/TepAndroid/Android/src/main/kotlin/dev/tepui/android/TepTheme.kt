package dev.tepui.android

import androidx.compose.material3.ColorScheme
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.luminance

/**
 * Derives a cohesive Material 3 [ColorScheme] from a base light/dark scheme and an application
 * brand accent color so controls, active navigation indicators, selected list rows, and
 * `Color.accentColor` surfaces harmonize instead of clashing with unrelated dynamic wallpaper hues.
 */
fun tepAccentColorScheme(
    base: ColorScheme,
    lightAccent: Color,
    darkAccent: Color,
    isDark: Boolean,
): ColorScheme {
    val accent = if (isDark) darkAccent else lightAccent
    val onAccent = if (accent.luminance() > 0.22f) {
        lerp(accent, Color.Black, 0.78f)
    } else {
        Color.White
    }
    val primaryContainer = if (isDark) {
        lerp(base.surface, accent, 0.28f)
    } else {
        lerp(Color.White, accent, 0.18f)
    }
    val onPrimaryContainer = if (isDark) {
        lerp(accent, Color.White, 0.65f)
    } else {
        lerp(accent, Color.Black, 0.65f)
    }
    val secondaryContainer = if (isDark) {
        lerp(base.surface, accent, 0.22f)
    } else {
        lerp(Color.White, accent, 0.14f)
    }
    val onSecondaryContainer = if (isDark) {
        lerp(accent, Color.White, 0.75f)
    } else {
        lerp(accent, Color.Black, 0.70f)
    }
    return base.copy(
        primary = accent,
        onPrimary = onAccent,
        primaryContainer = primaryContainer,
        onPrimaryContainer = onPrimaryContainer,
        secondaryContainer = secondaryContainer,
        onSecondaryContainer = onSecondaryContainer,
        surfaceTint = accent,
    )
}
