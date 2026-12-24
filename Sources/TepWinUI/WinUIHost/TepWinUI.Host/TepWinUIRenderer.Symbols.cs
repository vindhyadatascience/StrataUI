using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    // Fluent UI System Icons (MIT), copied next to the app from Assets/Fonts (strata-637.22). As
    // content of a referenced WinUI library they land under TepWinUI.Host/; an app that copies
    // them itself may put them at its root.
    private static readonly string? FluentFontsFolder =
        new[] { "TepWinUI.Host/Assets/Fonts", "Assets/Fonts" }.FirstOrDefault(folder =>
            File.Exists(Path.Combine(AppContext.BaseDirectory, folder, "FluentSystemIcons-Regular.ttf")) &&
            File.Exists(Path.Combine(AppContext.BaseDirectory, folder, "FluentSystemIcons-Filled.ttf")));

    private static bool HasFluentSystemIcons => FluentFontsFolder is not null;

    private static FontFamily? _fluentRegular, _fluentFilled, _segoeIcons;

    private static FontFamily FluentRegular => _fluentRegular ??=
        new FontFamily($"ms-appx:///{FluentFontsFolder}/FluentSystemIcons-Regular.ttf#FluentSystemIcons-Regular");

    private static FontFamily FluentFilled => _fluentFilled ??=
        new FontFamily($"ms-appx:///{FluentFontsFolder}/FluentSystemIcons-Filled.ttf#FluentSystemIcons-Filled");

    /// <summary>Segoe Fluent Icons (Windows 11), falling back to Segoe MDL2 Assets on Windows 10.</summary>
    internal static FontFamily SegoeIcons => _segoeIcons ??= new FontFamily("Segoe Fluent Icons, Segoe MDL2 Assets");

    /// <summary>
    /// Shows an SF Symbol: from Fluent UI System Icons when the symbol maps there
    /// (<paramref name="fluentIcon"/> is <c>r:</c>/<c>f:</c> + glyph for the regular/filled font),
    /// otherwise the Segoe glyph.
    /// </summary>
    private static void SetSymbol(FontIcon icon, string? fluentIcon, string? segoeGlyph)
    {
        (icon.FontFamily, icon.Glyph) = SymbolGlyph(fluentIcon, segoeGlyph);
    }

    /// <summary>The font and the character in it that draw a symbol.</summary>
    private static (FontFamily Font, string Glyph) SymbolGlyph(string? fluentIcon, string? segoeGlyph) =>
        HasFluentSystemIcons && fluentIcon is { Length: > 2 } && fluentIcon[1] == ':'
            ? (fluentIcon[0] == 'f' ? FluentFilled : FluentRegular, fluentIcon[2..])
            : (SegoeIcons, string.IsNullOrEmpty(segoeGlyph) ? "\uE946" : segoeGlyph);

    private static FontIcon SymbolIcon(string? fluentIcon, string? segoeGlyph)
    {
        var icon = new FontIcon();
        SetSymbol(icon, fluentIcon, segoeGlyph);
        return icon;
    }
}
