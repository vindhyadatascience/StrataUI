package dev.tepui.android

import androidx.compose.ui.text.font.DeviceFontFamilyName
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextGeometricTransform

/** The narrow letters that every Android has. */
private val condensed = FontFamily(
    listOf(FontWeight.Light, FontWeight.Normal, FontWeight.Medium, FontWeight.Bold).flatMap { weight ->
        listOf(FontStyle.Normal, FontStyle.Italic).map { Font(DeviceFontFamilyName("sans-serif-condensed"), weight, it) }
    },
)

/** Null for the font of the theme. */
internal fun tepFontFamily(isMonospaced: Boolean, isSerif: Boolean, width: Float): FontFamily? = when {
    isMonospaced -> FontFamily.Monospace
    isSerif -> FontFamily.Serif
    width < -0.0625f -> condensed
    else -> null
}

/** What the family has no letters for: they are drawn narrower or wider. */
internal fun tepFontTransform(isMonospaced: Boolean, isSerif: Boolean, width: Float): TextGeometricTransform? {
    val hasFamily = !isMonospaced && !isSerif
    val scale = when {
        width < -0.375f -> if (hasFamily) 0.8f else 0.7f
        width < -0.0625f -> if (hasFamily) 1f else 0.85f
        width < 0.0625f -> 1f
        else -> 1.2f
    }
    return if (scale == 1f) null else TextGeometricTransform(scaleX = scale)
}
