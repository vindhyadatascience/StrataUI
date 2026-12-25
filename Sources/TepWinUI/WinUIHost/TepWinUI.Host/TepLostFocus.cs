using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;

namespace TepWinUI.Host;

/// <summary>
/// When the control with the focus goes away or is disabled, WinUI gives the focus to another one, such as the
/// first text field of the page, which then opens its suggestions. Nobody asked for that, so it isn't done: a
/// disabled control has the focus again when it is enabled, and after one that is gone nothing has it.
/// Text fields, and controls whose focus the app follows, give it up before they are disabled.
/// </summary>
internal static class TepLostFocus
{
    private static bool _isWatching;
    private static bool _isInPage;
    /// <summary>The control that kept the focus, and whether because it was gone. A later move from it is one that somebody wants.</summary>
    private static (WeakReference<UIElement> Control, bool IsGone)? _kept;

    /// <summary>For all windows of the app.</summary>
    public static void Watch()
    {
        if (_isWatching) return;
        _isWatching = true;
        // A menu or dialog that closes takes the control with the focus along, and gives it back to the page.
        FocusManager.GotFocus += (_, e) => _isInPage = e.NewFocusedElement is UIElement element && IsInPage(element);
        FocusManager.LosingFocus += (_, e) =>
        {
            // Tab and the arrow keys have a direction. The input device says nothing here: it is the one that was used
            // last, even in another program.
            if (e.Direction != FocusNavigationDirection.None) return;
            if (e.OldFocusedElement is not UIElement old || e.NewFocusedElement is null) return;
            var isGone = !IsInPage(old);
            if (isGone && !_isInPage) return;
            if (!isGone && old is not Control { IsEnabled: false }) return;
            if (_kept is { } kept && kept.Control.TryGetTarget(out var control) && control == old && kept.IsGone == isGone) return;
            if (!e.TryCancel()) return;
            _kept = (new(old), isGone);
            if (!isGone) ((Control)old).IsEnabledChanged += Forget;
        };
    }

    private static void Forget(object sender, DependencyPropertyChangedEventArgs e)
    {
        ((Control)sender).IsEnabledChanged -= Forget;
        if (_kept is { } kept && kept.Control.TryGetTarget(out var control) && control == sender) _kept = null;
    }

    /// <summary>One that was just taken out still knows its parent, but isn't among its children.</summary>
    private static bool IsInPage(UIElement element)
    {
        if (element.XamlRoot?.Content is not { } root) return false;
        for (DependencyObject at = element; at != root;)
        {
            if (VisualTreeHelper.GetParent(at) is not { } parent) return false;
            if (!Enumerable.Range(0, VisualTreeHelper.GetChildrenCount(parent)).Any(i => VisualTreeHelper.GetChild(parent, i) == at)) return false;
            at = parent;
        }
        return true;
    }
}
