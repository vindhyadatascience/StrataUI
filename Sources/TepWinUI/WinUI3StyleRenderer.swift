import TepCore

/// Maps `TepCore` styling, typography, and shortcuts onto Windows 11 Fluent Design / WinUI 3 conventions.
public enum WinUI3StyleRenderer {

    /// Maps SwiftUI `Font.Design` to canonical Windows 11 typography families.
    public static func fluentFontFamily(for design: Font.Design) -> String {
        switch design {
        case .default, .rounded: return "Segoe UI Variable"
        case .monospaced: return "Cascadia Mono"
        case .serif: return "Georgia"
        }
    }

    /// The size a SwiftUI text style takes on Windows: the Fluent desktop type ramp (Body 14,
    /// BodyStrong 14 semibold for a headline, Caption 12, Subtitle 20, Title 28), which sits near
    /// macOS's sizes rather than the larger phone sizes `Font` carries. An explicit size is kept.
    public static func fluentFontSize(for font: Font) -> Double {
        guard let style = font.style else { return font.pointSize }
        switch style {
        case .largeTitle: return 28
        case .title: return 24
        case .title2: return 20
        case .title3: return 17
        case .headline: return 14
        case .subheadline: return 13
        case .body: return 14
        case .callout: return 13
        case .footnote: return 12
        case .caption: return 12
        case .caption2: return 11
        }
    }

    /// Maps SwiftUI `Font.Weight` to WinUI `Windows.UI.Text.FontWeights` names.
    public static func fluentFontWeight(for weight: Font.Weight) -> String {
        switch weight {
        case .ultraLight, .thin: return "Thin"
        case .light: return "Light"
        case .regular: return "Normal"
        case .medium: return "Medium"
        case .semibold: return "SemiBold"
        case .bold: return "Bold"
        case .heavy: return "ExtraBold"
        case .black: return "Black"
        }
    }

    /// Maps a SwiftUI button style to a WinUI 3 `ThemeResource` style key. A role only recolors
    /// the button (the host draws `.destructive` in the critical color), as in SwiftUI.
    /// Not a XAML resource: tells the host to draw a button without its Fluent background and border.
    public static let plainButtonStyleKey = "TepPlainButtonStyle"

    public static func fluentButtonStyleResource(styleName: String?, role: String?) -> String? {
        switch styleName {
        case "borderedProminent", "glassProminent": return "AccentButtonStyle"
        case "bordered", "glass": return "DefaultButtonStyle"
        // No bezel: the host draws just the label (see the renderer's plain button styling).
        case "plain", "borderless": return plainButtonStyleKey
        default:
            if role == "confirm" { return "AccentButtonStyle" }
            if role == "close" || role == "cancel" { return "DefaultButtonStyle" }
            return nil
        }
    }

    /// A color for the wire: `theme:<ResourceKey>` for styles that follow the light/dark theme
    /// (the host resolves the Fluent brush), otherwise `#AARRGGBB`.
    public static func fluentColorSpec(_ color: ColorValue) -> String {
        if let key = fluentThemeBrushKey(color.semantic) {
            // `.secondary.opacity(0.1)` and the like: the theme brush carries the style's own
            // alpha, so send how much of it to keep ("theme:<Key>@0.1000").
            let base = themeBaseOpacity(color.semantic)
            let keep = base > 0 ? min(1, max(0, color.opacity / base)) : 1
            return keep >= 0.9995 ? "theme:" + key : "theme:" + key + String(format: "@%.4f", keep)
        }
        return fluentColorHex(color)
    }

    /// The opacity a theme-dependent style has before any `.opacity(_:)`: the theme brush
    /// stands for exactly that.
    static func themeBaseOpacity(_ semantic: ColorValue.Semantic) -> Double {
        switch semantic {
        case .secondary: return ColorValue.secondary.opacity
        case .tertiary: return ColorValue.tertiary.opacity
        case .material: return 0.85
        case .separator: return 0.35
        default: return 1
        }
    }

    /// The Fluent theme brush for a theme-dependent semantic color, if it has one.
    public static func fluentThemeBrushKey(_ semantic: ColorValue.Semantic) -> String? {
        switch semantic {
        case .primary: return "TextFillColorPrimaryBrush"
        // The app's accent, as the native controls draw it (the host sets it from the
        // AccentColor color set, else it is the Windows accent).
        case .accent: return "AccentFillColorDefaultBrush"
        case .secondary: return "TextFillColorSecondaryBrush"
        case .tertiary: return "TextFillColorTertiaryBrush"
        // The content surface: a window's content sits on the layer fill over Mica, whose solid
        // equal is Tertiary (#282828 dark, #F9F9F9 light). Base, the bare window color, reads as
        // a dark band where a view paints .background to stay opaque over scrolled content.
        case .background: return "SolidBackgroundFillColorTertiaryBrush"
        case .secondaryBackground: return "SolidBackgroundFillColorSecondaryBrush"
        case .tertiaryBackground: return "SolidBackgroundFillColorTertiaryBrush"
        case .material: return "AcrylicInAppFillColorDefaultBrush"
        case .separator: return "DividerStrokeColorDefaultBrush"
        default: return nil
        }
    }

    /// Formats a `ColorValue` as `#AARRGGBB` for WinUI 3 `ColorHelper.FromArgb`.
    public static func fluentColorHex(_ color: ColorValue) -> String {
        func byte(_ v: Double) -> Int {
            min(255, max(0, Int((v * 255.0).rounded())))
        }
        let a = byte(color.opacity)
        let r = byte(color.red)
        let g = byte(color.green)
        let b = byte(color.blue)
        return String(format: "#%02X%02X%02X%02X", a, r, g, b)
    }

    /// Translates SwiftUI `EventModifiers` into Windows `VirtualKeyModifiers` strings.
    /// Automatically maps `.command` (macOS Cmd) to `"Control"` (Windows Ctrl) so shared
    /// `.keyboardShortcut("s", modifiers: .command)` feels authentically native on Windows.
    public static func windowsAcceleratorModifiers(from modifiers: EventModifiers) -> [String] {
        var result: [String] = []
        if modifiers.contains(.command) || modifiers.contains(.control) {
            result.append("Control")
        }
        if modifiers.contains(.shift) {
            result.append("Shift")
        }
        if modifiers.contains(.option) {
            result.append("Menu")
        }
        return result
    }

    /// Standard XAML snippets used with `XamlReader.Load` for Fluent materials.
    public static let micaBackdropXAML = "<MicaBackdrop xmlns=\"http://schemas.microsoft.com/winfx/2006/xaml/presentation\" />"
    public static let acrylicBackdropXAML = "<DesktopAcrylicBackdrop xmlns=\"http://schemas.microsoft.com/winfx/2006/xaml/presentation\" />"
}
