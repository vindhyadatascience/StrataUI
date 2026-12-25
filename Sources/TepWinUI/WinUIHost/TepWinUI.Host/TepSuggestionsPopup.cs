using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Controls.Primitives;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using Windows.System;

namespace TepWinUI.Host;

/// <summary>
/// What a text field suggests: over the page, right under the field (or above it, where there is
/// more room) and as wide. The field keeps the focus, also when a suggestion is clicked. Down goes
/// from the field into the suggestions, Up from the first one back, and Escape puts them away.
/// </summary>
internal sealed class TepSuggestionsPopup
{
    private const double MostHeight = 280, Gap = 4;

    private readonly FrameworkElement _anchor;
    private readonly Panel _body;
    private readonly Action _dismiss;
    private readonly Action<Control> _leave;
    private readonly FlyoutPresenter _surface;
    private readonly Popup _popup;
    private Control? _field;

    /// <param name="dismiss">The person puts the suggestions away.</param>
    /// <param name="leave">The focus went from the suggestions to neither them nor the field.</param>
    public TepSuggestionsPopup(FrameworkElement anchor, Panel body, Action dismiss, Action<Control> leave)
    {
        (_anchor, _body, _dismiss, _leave) = (anchor, body, dismiss, leave);
        _surface = new FlyoutPresenter
        {
            Content = body,
            MinWidth = 0,
            MinHeight = 0,
            MaxWidth = double.PositiveInfinity,
            Padding = new Thickness(12),
            IsTabStop = false,
            RequestedTheme = anchor.ActualTheme,
            Shadow = new ThemeShadow(),
            Translation = new System.Numerics.Vector3(0, 0, 32),
        };
        _popup = new Popup { XamlRoot = anchor.XamlRoot, Child = _surface };
        _surface.KeyDown += OnSuggestionKey;
        _surface.LostFocus += OnLostFocus;
        _anchor.PreviewKeyDown += OnFieldKey;
        _anchor.LayoutUpdated += OnLayoutUpdated;
        _anchor.EffectiveViewportChanged += OnViewportChanged;
        Update();
        _popup.IsOpen = true;
    }

    public bool HasFocus => FocusedElement is { } focused && IsIn(focused, _surface);

    private DependencyObject? FocusedElement =>
        _anchor.XamlRoot is { } root ? FocusManager.GetFocusedElement(root) as DependencyObject : null;

    /// <summary>After the suggestions changed.</summary>
    public void Update()
    {
        // Clicking one must not take the focus from the field.
        KeepFocus(_body);
        Place();
    }

    /// <summary>Returns the field if it has to get the focus back.</summary>
    public Control? Close()
    {
        var back = HasFocus ? _field : null;
        _surface.LostFocus -= OnLostFocus;
        _anchor.PreviewKeyDown -= OnFieldKey;
        _anchor.LayoutUpdated -= OnLayoutUpdated;
        _anchor.EffectiveViewportChanged -= OnViewportChanged;
        _popup.IsOpen = false;
        _surface.Content = null;
        _popup.Child = null;
        return back;
    }

    private static void KeepFocus(DependencyObject at)
    {
        if (at is Control control) control.AllowFocusOnInteraction = false;
        for (var i = 0; i < VisualTreeHelper.GetChildrenCount(at); i++) KeepFocus(VisualTreeHelper.GetChild(at, i));
    }

    private static bool IsIn(DependencyObject element, DependencyObject container)
    {
        for (DependencyObject? at = element; at is not null; at = VisualTreeHelper.GetParent(at))
        {
            if (ReferenceEquals(at, container)) return true;
        }
        return false;
    }

    private void OnLayoutUpdated(object? sender, object e) => Place();

    private void OnViewportChanged(FrameworkElement sender, EffectiveViewportChangedEventArgs args) => Place();

    private void Place()
    {
        if (_anchor.XamlRoot is not { } root || _anchor.ActualWidth <= 0) return;
        var at = _anchor.TransformToVisual(null).TransformBounds(new Windows.Foundation.Rect(0, 0, _anchor.ActualWidth, _anchor.ActualHeight));
        var below = root.Size.Height - at.Bottom - 2 * Gap;
        var above = at.Top - 2 * Gap;
        Set(_surface.Width, at.Width, w => _surface.Width = w);
        _body.Measure(new Windows.Foundation.Size(Math.Max(at.Width - 26, 0), double.PositiveInfinity));
        var wanted = Math.Min(_body.DesiredSize.Height + 26, MostHeight); // with the padding and border
        var isBelow = wanted <= below || below >= above;
        var height = Math.Max(Math.Min(wanted, isBelow ? below : above), 0);
        Set(_surface.MaxHeight, height, h => _surface.MaxHeight = h);
        Set(_popup.HorizontalOffset, at.Left, x => _popup.HorizontalOffset = x);
        Set(_popup.VerticalOffset, isBelow ? at.Bottom + Gap : at.Top - Gap - height, y => _popup.VerticalOffset = y);
    }

    /// <summary>Only a change: each one updates the layout, which comes back here.</summary>
    private static void Set(double now, double value, Action<double> set)
    {
        if (double.IsNaN(now) || Math.Abs(now - value) > 0.5) set(value);
    }

    private void OnFieldKey(object sender, KeyRoutedEventArgs e)
    {
        if (e.Key == VirtualKey.Escape)
        {
            e.Handled = true;
            _dismiss();
        }
        else if (e.Key == VirtualKey.Down && FocusedElement is Control field and not TextBox { AcceptsReturn: true } and not RichEditBox &&
            FocusManager.FindFirstFocusableElement(_body) is Control first)
        {
            e.Handled = true;
            EnterFrom(field, first);
        }
    }

    private void EnterFrom(Control field, Control first)
    {
        _field = field;
        first.Focus(FocusState.Keyboard);
    }

    private void OnSuggestionKey(object sender, KeyRoutedEventArgs e)
    {
        switch (e.Key)
        {
            case VirtualKey.Escape:
                e.Handled = true;
                _dismiss();
                break;
            case VirtualKey.Down or VirtualKey.Up:
                e.Handled = true;
                var direction = e.Key == VirtualKey.Down ? FocusNavigationDirection.Down : FocusNavigationDirection.Up;
                var options = new FindNextElementOptions { SearchRoot = _surface };
                if (FocusManager.FindNextElement(direction, options) is Control next) next.Focus(FocusState.Keyboard);
                else if (e.Key == VirtualKey.Up) _field?.Focus(FocusState.Keyboard);
                break;
        }
    }

    private void OnLostFocus(object sender, RoutedEventArgs e)
    {
        if (_field is { } field && FocusedElement is { } focused && !IsIn(focused, _surface) && !ReferenceEquals(focused, field)) _leave(field);
    }
}
