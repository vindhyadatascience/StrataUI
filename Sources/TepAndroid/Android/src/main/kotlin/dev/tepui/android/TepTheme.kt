package dev.tepui.android

import android.content.Context
import androidx.compose.material3.ColorScheme
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.luminance
import org.json.JSONObject
import java.io.File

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
    val rawAccent = if (isDark) darkAccent else lightAccent
    // Ensure dark-mode accent achieves legible contrast on dark Material surfaces while
    // preserving the brand hue.
    val accent = if (isDark && rawAccent.luminance() < 0.24f) {
        // As far as white text on it can still be read.
        listOf(0.24f, 0.18f, 0.12f, 0.06f, 0f).map { lerp(rawAccent, Color.White, it) }.first { it.luminance() <= 0.3f }
    } else {
        rawAccent
    }
    // White needs a contrast of 3.
    val onAccent = if (accent.luminance() > 0.3f) {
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

private fun parseXcodeColorComponent(raw: Any?): Float? {
    if (raw == null || raw === JSONObject.NULL) return null
    if (raw is Number) {
        val d = raw.toFloat()
        return if (d > 1f) (d / 255f).coerceIn(0f, 1f) else d.coerceIn(0f, 1f)
    }
    val trimmed = raw.toString().trim()
    if (trimmed.startsWith("0x", ignoreCase = true)) {
        val parsed = trimmed.substring(2).toIntOrNull(16) ?: return null
        return (parsed / 255f).coerceIn(0f, 1f)
    }
    val parsed = trimmed.toFloatOrNull() ?: return null
    return if (parsed > 1f) (parsed / 255f).coerceIn(0f, 1f) else parsed.coerceIn(0f, 1f)
}

/**
 * Parses light and dark appearances from a standard Xcode `.colorset/Contents.json` manifest
 * (supporting hex `"0xB5"`, normalized floats `"0.71"`, and 0..255 numeric strings).
 */
fun tepParseXcodeColorSet(jsonText: String): Pair<Color, Color>? {
    val root = runCatching { JSONObject(jsonText) }.getOrNull() ?: return null
    val colors = root.optJSONArray("colors") ?: return null
    var lightColor: Color? = null
    var darkColor: Color? = null
    var fallbackColor: Color? = null

    for (i in 0 until colors.length()) {
        val entry = colors.optJSONObject(i) ?: continue
        val colorObj = entry.optJSONObject("color") ?: continue
        val comps = colorObj.optJSONObject("components") ?: continue
        val r = parseXcodeColorComponent(comps.opt("red")) ?: 0f
        val g = parseXcodeColorComponent(comps.opt("green")) ?: 0f
        val b = parseXcodeColorComponent(comps.opt("blue")) ?: 0f
        val a = parseXcodeColorComponent(comps.opt("alpha")) ?: 1f
        val parsed = Color(red = r, green = g, blue = b, alpha = a)
        if (fallbackColor == null) fallbackColor = parsed

        val appearances = entry.optJSONArray("appearances")
        var isDark = false
        var isLight = false
        if (appearances != null) {
            for (j in 0 until appearances.length()) {
                val app = appearances.optJSONObject(j) ?: continue
                if (app.optString("appearance") == "luminosity") {
                    when (app.optString("value")) {
                        "dark" -> isDark = true
                        "light" -> isLight = true
                    }
                }
            }
        }
        when {
            isDark -> if (darkColor == null) darkColor = parsed
            isLight || appearances == null || appearances.length() == 0 -> if (lightColor == null) lightColor = parsed
        }
    }
    val resolvedLight = lightColor ?: fallbackColor ?: darkColor ?: return null
    return resolvedLight to (darkColor ?: resolvedLight)
}

/**
 * Discovers an Xcode-standard `AccentColor.colorset/Contents.json` bundled inside Android
 * APK assets (`Assets.xcassets/AccentColor.colorset/Contents.json` or `AccentColor.colorset/Contents.json`)
 * or extracted SwiftPM resource bundles under `context.filesDir`.
 */
fun tepResolveAssetCatalogAccentColors(context: Context): Pair<Color, Color>? {
    val assetCandidates = listOf(
        "Assets.xcassets/AccentColor.colorset/Contents.json",
        "AccentColor.colorset/Contents.json",
        "Assets/AccentColor.colorset/Contents.json",
    )
    for (path in assetCandidates) {
        val text = runCatching {
            context.assets.open(path).bufferedReader().use { it.readText() }
        }.getOrNull()
        if (text != null) {
            tepParseXcodeColorSet(text)?.let { return it }
        }
    }
    val extractedRoot = context.filesDir
    val bundleFiles = extractedRoot.listFiles { f -> f.isDirectory && f.name.endsWith(".bundle") } ?: emptyArray()
    for (bundleDir in bundleFiles) {
        val manifest = File(bundleDir, "Assets.xcassets/AccentColor.colorset/Contents.json")
            .takeIf { it.isFile }
            ?: File(bundleDir, "AccentColor.colorset/Contents.json").takeIf { it.isFile }
        if (manifest != null) {
            val text = runCatching { manifest.readText() }.getOrNull()
            if (text != null) {
                tepParseXcodeColorSet(text)?.let { return it }
            }
        }
    }
    return null
}
