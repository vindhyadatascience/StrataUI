using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Media.Imaging;
using TepWinUI.Core;

namespace TepWinUI.Host;

// .pickerStyle, .textFieldStyle, .listStyle, .tint, .badge and Image sources/content modes
// (strata-637.7). Cases in docs/conformance/styles.md.
public sealed partial class TepWinUIRenderer
{
    // ---- Picker styles ----------------------------------------------------------------------

    /// <summary>.pickerStyle(.segmented): a SelectorBar, one item per option, "More" for the rest.</summary>
    private TepSelectorBar CreateSegmentedPicker(ulong handle)
    {
        var bar = new TepSelectorBar();
        bar.Chosen += index =>
        {
            if (!_isApplyingProperties) _events.SendSelectionChanged(handle, index);
        };
        return bar;
    }

    private static void ApplySegmentedPicker(TepSelectorBar bar, TepWinUIWidgetNode node)
        => bar.Apply(node.Options ?? Array.Empty<string>(), node.SelectedIndex, node.Title ?? string.Empty);

    /// <summary>.pickerStyle(.inline): the options laid out as radio buttons under the label.</summary>
    private RadioButtons CreateInlinePicker(ulong handle)
    {
        var radios = new RadioButtons();
        radios.SelectionChanged += (_, _) =>
        {
            if (!_isApplyingProperties && radios.SelectedIndex >= 0 && radios.IsLoaded) _events.SendSelectionChanged(handle, radios.SelectedIndex);
        };
        // RadioButtons drops a selection made before its items are realized; restore it on load.
        radios.Loaded += (_, _) =>
        {
            if (radios.Tag is int wanted && radios.SelectedIndex != wanted)
            {
                _isApplyingProperties = true;
                try { radios.SelectedIndex = wanted; } finally { _isApplyingProperties = false; }
            }
        };
        return radios;
    }

    private static void ApplyInlinePicker(RadioButtons radios, TepWinUIWidgetNode node)
    {
        radios.Header = VisibleLabel(node);
        NameHiddenLabel(radios, node);
        var options = node.Options ?? Array.Empty<string>();
        if (radios.ItemsSource is not IReadOnlyList<string> current || !current.SequenceEqual(options))
        {
            radios.ItemsSource = options.ToList();
        }
        radios.Tag = node.SelectedIndex;
        if (node.SelectedIndex >= 0 && node.SelectedIndex < options.Count) radios.SelectedIndex = node.SelectedIndex;
    }

    // ---- TextField styles -------------------------------------------------------------------

    private static readonly string[] PlainTextBoxKeys =
    {
        "TextControlBackground", "TextControlBackgroundPointerOver", "TextControlBackgroundFocused", "TextControlBackgroundDisabled",
        "TextControlBorderBrush", "TextControlBorderBrushPointerOver", "TextControlBorderBrushFocused", "TextControlBorderBrushDisabled",
    };

    /// <summary>
    /// .textFieldStyle(.plain): no box, no border, no focus underline (lightweight styling
    /// resources, set before the template applies). .roundedBorder / automatic: the Fluent box.
    /// </summary>
    private static void ApplyTextFieldStyle(Control box, string? style)
    {
        var plain = style == "plain";
        foreach (var key in PlainTextBoxKeys)
        {
            if (plain) box.Resources[key] = new SolidColorBrush(Microsoft.UI.Colors.Transparent);
            else box.Resources.Remove(key);
        }
        if (plain)
        {
            box.BorderThickness = new Thickness(0);
            box.Padding = new Thickness(0, 4, 0, 4);
        }
        else
        {
            box.ClearValue(Control.BorderThicknessProperty);
            // Fluent's own (10, 5, 6, 6) makes a box of text 33 high, beside buttons of 32.
            if (box is not TextBox { AcceptsReturn: false }) box.ClearValue(Control.PaddingProperty);
            else box.Padding = new Thickness(10, 5, 6, 5);
        }
    }

    // ---- Button styles ----------------------------------------------------------------------

    /// Sent for .buttonStyle(.plain) / .borderless (WinUI3StyleRenderer.plainButtonStyleKey).
    private const string PlainButtonStyleKey = "TepPlainButtonStyle";

    private static readonly string[] PlainButtonKeys =
    {
        "ButtonBackground", "ButtonBackgroundPointerOver", "ButtonBackgroundPressed", "ButtonBackgroundDisabled",
        "ButtonBorderBrush", "ButtonBorderBrushPointerOver", "ButtonBorderBrushPressed", "ButtonBorderBrushDisabled",
    };

    /// The room around a button's label for `.controlSize`; null leaves Fluent's own (11, 5, 11, 6).
    private static Thickness? ButtonPadding(string? controlSize) => controlSize switch
    {
        "mini" => new Thickness(6, 0, 6, 1),
        "small" => new Thickness(8, 2, 8, 3),
        "large" => new Thickness(18, 9, 18, 10),
        "extraLarge" => new Thickness(24, 13, 24, 14),
        _ => null,
    };

    /// <summary>
    /// The height a bordered button has with one line of text. A button with only an icon or
    /// smaller text would be a little lower, and sit unevenly beside a text box or another button.
    /// Null for a plain button, and for one whose frame asks for less.
    /// </summary>
    private static double? StandardButtonHeight(TepWinUIWidgetNode node, FrameworkElement element) =>
        element is Button or DropDownButton && node.FluentButtonStyle != PlainButtonStyleKey && node.Height is not < 32 && node.MaxHeight is not < 32 ? 32 : null;

    /// <summary>
    /// .buttonStyle(.plain) / .borderless: just the label, no Fluent background or border
    /// (lightweight styling resources, set before the template applies), and no padding so the
    /// label's own frame sets the size. Other styles keep the Fluent button.
    /// </summary>
    private static void ApplyPlainButtonStyle(Button button, bool plain)
    {
        foreach (var key in PlainButtonKeys)
        {
            if (plain) button.Resources[key] = new SolidColorBrush(Microsoft.UI.Colors.Transparent);
            else button.Resources.Remove(key);
        }
        if (plain)
        {
            button.BorderThickness = new Thickness(0);
            button.Padding = new Thickness(0);
            button.MinWidth = 0;
        }
        else
        {
            button.ClearValue(Control.BorderThicknessProperty);
            button.ClearValue(Control.PaddingProperty);
            button.ClearValue(FrameworkElement.MinWidthProperty);
        }
    }

    /// <summary>
    /// A Menu's button style. AccentButtonStyle has a push button's template, without the arrow, so a
    /// prominent one keeps its own and takes the accent colors, in each of its states.
    /// </summary>
    private void ApplyMenuButtonStyle(DropDownButton button, TepWinUIWidgetNode node)
    {
        var plain = node.FluentButtonStyle == PlainButtonStyleKey;
        var prominent = node.FluentButtonStyle == "AccentButtonStyle";
        Brush? Normal(string part, bool isFilled) =>
            prominent ? ThemeBrush("AccentButton" + part) : plain && isFilled ? new SolidColorBrush(Microsoft.UI.Colors.Transparent) : null;
        SetOptional(button, Control.BackgroundProperty, Normal("Background", true));
        SetOptional(button, Control.BorderBrushProperty, Normal("BorderBrush", true));
        if (node.ForegroundHex is null) SetOptional(button, Control.ForegroundProperty, Normal("Foreground", false));
        foreach (var state in new[] { "", "PointerOver", "Pressed", "Disabled" })
        {
            foreach (var part in new[] { "Background", "BorderBrush", "Foreground" }) Set("Button" + part + state, "AccentButton" + part + state);
            Set("DropDownButtonForegroundSecondary" + state, "AccentButtonForeground" + state); // the arrow
        }

        void Set(string key, string accent)
        {
            if (prominent && ThemeBrush(accent) is { } brush) button.Resources[key] = brush;
            else button.Resources.Remove(key);
        }
    }

    // ---- List styles ------------------------------------------------------------------------

    /// <summary>
    /// .listStyle: inset / insetGrouped / grouped draw the rows on a rounded card inset from
    /// the edges; sidebar uses compact rows on the pane background; plain / automatic are flush.
    /// </summary>
    private void ApplyListStyle(TepWinUIWidgetNode node, Panel list)
    {
        if (list is not StackPanel stack) return;
        switch (node.ListStyle)
        {
            case "inset":
            case "insetGrouped":
            case "grouped":
                stack.Background = ThemeBrush("CardBackgroundFillColorDefaultBrush");
                stack.BorderBrush = ThemeBrush("CardStrokeColorDefaultBrush");
                stack.BorderThickness = new Thickness(1);
                stack.CornerRadius = new CornerRadius(8);
                stack.Padding = new Thickness(4);
                stack.Margin = node.ListStyle == "grouped" ? new Thickness(0) : new Thickness(12, 4, 12, 4);
                break;
            case "sidebar":
                stack.Background = null;
                stack.BorderThickness = new Thickness(0);
                stack.CornerRadius = new CornerRadius(0);
                stack.Padding = new Thickness(4, 0, 4, 0);
                stack.Spacing = 2;
                break;
            default:
                if (node.BackgroundHex is null) stack.ClearValue(Panel.BackgroundProperty);
                stack.ClearValue(StackPanel.BorderThicknessProperty);
                stack.ClearValue(StackPanel.CornerRadiusProperty);
                if (node.Padding is null) stack.ClearValue(StackPanel.PaddingProperty);
                break;
        }
    }

    // ---- Tint -------------------------------------------------------------------------------

    // Lightweight-styling keys that carry the accent color in the Fluent control templates;
    // set on a view, they apply to the controls inside it (resource lookup walks up the tree).
    private static readonly string[] TintKeys =
    {
        "AccentButtonBackground", "AccentButtonBackgroundPointerOver", "AccentButtonBackgroundPressed",
        "ToggleSwitchFillOn", "ToggleSwitchFillOnPointerOver", "ToggleSwitchFillOnPressed",
        "ToggleSwitchStrokeOn", "ToggleSwitchStrokeOnPointerOver", "ToggleSwitchStrokeOnPressed",
        "SliderTrackValueFill", "SliderTrackValueFillPointerOver", "SliderTrackValueFillPressed",
        "SliderThumbBackground", "SliderThumbBackgroundPointerOver", "SliderThumbBackgroundPressed",
        "CheckBoxCheckBackgroundFillChecked", "CheckBoxCheckBackgroundFillCheckedPointerOver", "CheckBoxCheckBackgroundFillCheckedPressed",
        "CheckBoxCheckBackgroundStrokeChecked", "CheckBoxCheckBackgroundStrokeCheckedPointerOver", "CheckBoxCheckBackgroundStrokeCheckedPressed",
        "RadioButtonOuterEllipseCheckedFill", "RadioButtonOuterEllipseCheckedFillPointerOver", "RadioButtonOuterEllipseCheckedFillPressed",
        "RadioButtonOuterEllipseCheckedStroke", "RadioButtonOuterEllipseCheckedStrokePointerOver", "RadioButtonOuterEllipseCheckedStrokePressed",
        "HyperlinkButtonForeground", "HyperlinkButtonForegroundPointerOver", "HyperlinkButtonForegroundPressed",
        "SelectorBarSelectedPillBackground", "SelectorBarItemPillFill",
        "ProgressBarForeground", "ProgressRingForegroundThemeBrush",
    };

    private readonly HashSet<FrameworkElement> _tinted = new();

    /// <summary>.tint(_:): the accent color of the controls in this view.</summary>
    private void ApplyTint(FrameworkElement element, string? tintHex)
    {
        if (BrushFrom(tintHex) is not { } brush)
        {
            if (_tinted.Remove(element))
            {
                foreach (var key in TintKeys) element.Resources.Remove(key);
                if (element is ProgressBar or ProgressRing) ((Control)element).ClearValue(Control.ForegroundProperty);
            }
            return;
        }
        _tinted.Add(element);
        foreach (var key in TintKeys) element.Resources[key] = brush;
        if (element is ProgressBar or ProgressRing) ((Control)element).Foreground = brush;
    }

    // ---- Images -----------------------------------------------------------------------------

    private static readonly string[] ImageExtensions = { "", ".png", ".jpg", ".jpeg", ".gif", ".bmp", ".svg" };

    /// <summary>
    /// Image(_ name:) loads Assets/&lt;name&gt;(.png|.jpg|…) next to the app; Image(filePath:) and URL
    /// images load from their location. Not resizable: natural size; .resizable(): fills its frame;
    /// with .aspectRatio(contentMode: .fit/.fill): Uniform / UniformToFill (cropped to the frame).
    /// </summary>
    private static void ApplyImageSource(Microsoft.UI.Xaml.Controls.Image img, TepWinUIWidgetNode node)
    {
        img.Stretch = !node.ImageResizable ? Stretch.None : node.ImageContentMode switch
        {
            "fit" => Stretch.Uniform,
            "fill" => Stretch.UniformToFill,
            _ => Stretch.Fill,
        };
        if (!string.IsNullOrEmpty(node.ImageDataBase64)) return; // decoded by the caller
        var location = ResolveImageLocation(node);
        if (location is null || string.Equals(img.Tag as string, location, StringComparison.Ordinal)) return;
        if (Uri.TryCreate(location, UriKind.Absolute, out var uri))
        {
            img.Source = ImageSourceFor(uri);
            img.Tag = location;
        }
    }

    private static ImageSource ImageSourceFor(Uri uri) =>
        uri.AbsoluteUri.EndsWith(".svg", StringComparison.OrdinalIgnoreCase) ? SvgSource(uri) : new BitmapImage(uri);

    /// <summary>An SVG file, its style sheet written onto its shapes (see <see cref="SvgStyles"/>).</summary>
    private static SvgImageSource SvgSource(Uri uri)
    {
        string? inlined = null;
        try
        {
            if (uri.IsFile) inlined = SvgStyles.Inline(File.ReadAllText(uri.LocalPath));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            // Left to SvgImageSource, which reports the file it can't open.
        }
        if (inlined is null) return new SvgImageSource(uri);
        var source = new SvgImageSource();
        _ = source.SetSourceAsync(new MemoryStream(System.Text.Encoding.UTF8.GetBytes(inlined)).AsRandomAccessStream());
        return source;
    }

    private static string? ResolveImageLocation(TepWinUIWidgetNode node)
    {
        if (!string.IsNullOrEmpty(node.UrlString))
        {
            var url = node.UrlString!;
            if (Uri.TryCreate(url, UriKind.Absolute, out var u) && !u.IsFile) return url;
            var path = Path.IsPathRooted(url) ? url : Path.Combine(AppContext.BaseDirectory, url);
            return new Uri(path).AbsoluteUri;
        }
        return string.IsNullOrEmpty(node.ImageName) ? null : ImageLocation(node.ImageName);
    }

    /// <summary>The file of an image name: a path, or a name in the app's Assets folder.</summary>
    private static string? ImageLocation(string name)
    {
        foreach (var folder in new[] { Path.Combine(AppContext.BaseDirectory, "Assets"), AppContext.BaseDirectory })
        {
            foreach (var ext in ImageExtensions)
            {
                var candidate = Path.Combine(folder, name + ext);
                if (File.Exists(candidate)) return new Uri(candidate).AbsoluteUri;
            }
        }
        return null;
    }

    // ---- Badges -----------------------------------------------------------------------------

    private static InfoBadge MakeBadge(string text) =>
        int.TryParse(text, out var n) ? new InfoBadge { Value = n } : new InfoBadge(); // non-numeric: a dot

    private static bool IsTabContent(TepWinUIWidgetNode? parent) => parent?.Kind == "tabView";

    /// <summary>
    /// .badge on a TabView tab's content badges its navigation item; on any other view (list
    /// rows) an InfoBadge at the trailing edge (SyncShadow's overlay host).
    /// </summary>
    private void SyncBadges()
    {
        foreach (var node in _store.Nodes.Values)
        {
            if (node.Kind != "tabView" || !_elements.TryGetValue(node.Handle, out var el) || el is not NavigationView nav) continue;
            // The shown page is the first child. Its overlay may have been made before the node knew it was a tab's content.
            var page = node.SafeChildren.FirstOrDefault();
            if (_decorations.TryGetValue(page, out var d) && d.ShadowHost is { } host)
                foreach (var stale in host.Children.OfType<InfoBadge>().ToList()) host.Children.Remove(stale);
            var tabs = TabPaneOf(nav).Tabs;
            for (var i = 0; i < tabs.Count; i++)
            {
                var item = tabs[i];
                var text = node.TabBadges?.ElementAtOrDefault(i);
                if (string.IsNullOrEmpty(text)) text = i == node.SelectedIndex ? _store.Nodes.GetValueOrDefault(page)?.BadgeText : null;
                var current = item.InfoBadge is { } b ? (b.Value >= 0 ? b.Value.ToString() : "•") : null;
                var wanted = text is null ? null : (int.TryParse(text, out var n) ? n.ToString() : "•");
                if (current != wanted) item.InfoBadge = text is null ? null : MakeBadge(text);
            }
        }
    }
}
