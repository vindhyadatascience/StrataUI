using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Markup;
using Microsoft.UI.Xaml.Media;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    // Theme brushes (strata-637.18). A brush looked up in code is a fixed color: XamlControlsResources
    // resolves even its Light/Dark theme dictionaries against the app's theme, so a looked-up brush
    // can't follow the window into the other theme. WinUI does re-resolve {ThemeResource} references
    // of elements in the live tree, so each key is read from a hidden probe element whose Background
    // is {ThemeResource key}, and every node is re-applied when the window's theme changes.
    private static Panel? _themeProbeHost;
    private static readonly Dictionary<string, Border> _themeProbes = new();

    /// <summary>
    /// Gives the renderer a (collapsed) panel in the window's live tree to resolve theme brushes in.
    /// Without one, brushes come from the application resources for the app's theme.
    /// </summary>
    public void AttachThemeProbeHost(Panel host)
    {
        if (ReferenceEquals(_themeProbeHost, host)) return;
        _themeProbeHost = host;
        _themeProbes.Clear();
    }

    private ElementTheme _appliedTheme = ElementTheme.Default;

    /// <summary>
    /// Called by the window when its content's actual theme changes (system switch or an explicit
    /// RequestedTheme): re-resolves every theme brush the host has applied.
    /// </summary>
    public void ApplyTheme(ElementTheme theme)
    {
        if (theme == _appliedTheme) return;
        var first = _appliedTheme == ElementTheme.Default;
        _appliedTheme = theme;
        if (first) return; // brushes were resolved for this theme as the nodes were created
        // Let the theme change reach the probes before reading them back.
        (_themeProbeHost?.DispatcherQueue ?? Microsoft.UI.Dispatching.DispatcherQueue.GetForCurrentThread())
            ?.TryEnqueue(Microsoft.UI.Dispatching.DispatcherQueuePriority.Low, ReapplyThemeBrushes);
    }

    private void ReapplyThemeBrushes()
    {
        foreach (var node in _store.Nodes.Values.ToList())
        {
            OnNodeUpdated(node);
            // Dividers take their stroke when created; an explicit .background still wins.
            if (node.Kind == "divider" && node.BackgroundHex is null &&
                _elements.TryGetValue(node.Handle, out var el) && ContentElementOf(node.Handle, el) is Border line)
            {
                line.Background = DividerBrush();
            }
        }
        OnBatchApplied();
    }

    /// <summary>Whether the window (or, before it has content, the app) is in Dark Mode.</summary>
    private static bool IsDarkTheme => _themeProbeHost is { } host
        ? host.ActualTheme == ElementTheme.Dark
        : Application.Current.RequestedTheme == ApplicationTheme.Dark;

    /// <summary>A Fluent theme brush for the window's current theme.</summary>
    internal static Brush? ThemeBrush(string key)
    {
        if (_themeProbeHost is { } host)
        {
            if (!_themeProbes.TryGetValue(key, out var probe))
            {
                try
                {
                    probe = (Border)XamlReader.Load(
                        "<Border xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' " +
                        $"Background='{{ThemeResource {key}}}'/>");
                }
                catch (Exception)
                {
                    probe = new Border(); // not a resource key: fall through to the app lookup
                }
                host.Children.Add(probe);
                _themeProbes[key] = probe;
            }
            if (probe.Background is { } themed) return themed;
        }
        return Application.Current.Resources.TryGetValue(key, out var value) ? value as Brush : null;
    }

    private static Brush DividerBrush() =>
        ThemeBrush("DividerStrokeColorDefaultBrush") ?? new SolidColorBrush(Microsoft.UI.Colors.Gray);
}
