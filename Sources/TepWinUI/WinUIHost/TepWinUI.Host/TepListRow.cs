using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Automation.Provider;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using Windows.System;

namespace TepWinUI.Host;

/// <summary>
/// A row of a <c>List(selection:)</c> that is not a button itself. A click anywhere in it, Space or
/// Enter selects it, the arrow keys go to the next one, and it looks and reads like a native list item.
/// </summary>
internal sealed class TepListRow : Grid
{
    private readonly Border _indicator;
    private UIElement? _view;
    private bool _isSelected, _isHovered, _isPressed;

    public TepListRow()
    {
        Margin = new Thickness(4, 1, 4, 1); // as the rows that are buttons
        CornerRadius = new CornerRadius(4);
        IsTabStop = true;
        UseSystemFocusVisuals = true;
        _indicator = TepWinUIRenderer.SelectionIndicator();
        Children.Add(_indicator);
        Paint();
        PointerEntered += (_, _) => { _isHovered = true; Paint(); };
        PointerExited += (_, _) => { _isHovered = _isPressed = false; Paint(); };
        PointerPressed += (_, e) => { _isPressed = !IsInControl(e.OriginalSource); Paint(); };
        PointerReleased += (_, _) => { _isPressed = false; Paint(); };
        PointerCanceled += (_, _) => { _isHovered = _isPressed = false; Paint(); };
        PointerCaptureLost += (_, _) => { _isPressed = false; Paint(); };
        Tapped += (_, e) =>
        {
            if (IsInControl(e.OriginalSource)) return;
            Focus(FocusState.Pointer);
            Choose(IsDown(VirtualKey.Control), IsDown(VirtualKey.Shift));
        };
        KeyDown += (_, e) =>
        {
            if (!ReferenceEquals(e.OriginalSource, this)) return;
            switch (e.Key)
            {
                case VirtualKey.Space or VirtualKey.Enter:
                    Choose(IsDown(VirtualKey.Control), IsDown(VirtualKey.Shift));
                    e.Handled = true;
                    break;
                case VirtualKey.Up or VirtualKey.Down:
                    DependencyObject? list = this;
                    while (list is not null and not ScrollViewer) list = VisualTreeHelper.GetParent(list);
                    if (list is null) break;
                    e.Handled = FocusManager.TryMoveFocus(e.Key == VirtualKey.Up ? FocusNavigationDirection.Up : FocusNavigationDirection.Down,
                        new FindNextElementOptions { SearchRoot = list });
                    break;
            }
        };
    }

    /// <summary>
    /// What a click does, with Ctrl (add it or take it out) and Shift (all rows up to it). The app then
    /// says whether the row is selected.
    /// </summary>
    public Action<bool, bool>? Chosen { get; set; }

    /// <summary>The list that the row is in.</summary>
    public ulong List { get; set; }

    public bool IsEnabled { get; private set; } = true;

    /// <summary>The row's own view.</summary>
    public UIElement? View
    {
        get => _view;
        set
        {
            if (ReferenceEquals(_view, value) && (value is null || Children.Contains(value))) return;
            if (_view is not null) Children.Remove(_view);
            _view = value;
            if (value is not null) Children.Add(value);
        }
    }

    public void Show(bool isSelected, bool isEnabled)
    {
        IsEnabled = IsTabStop = isEnabled;
        var changed = _isSelected != isSelected;
        _isSelected = isSelected;
        Paint();
        if (changed && isSelected && AutomationPeer.ListenerExists(AutomationEvents.SelectionItemPatternOnElementSelected))
            FrameworkElementAutomationPeer.FromElement(this)?.RaiseAutomationEvent(AutomationEvents.SelectionItemPatternOnElementSelected);
    }

    private void Choose(bool toggles, bool extends)
    {
        if (IsEnabled) Chosen?.Invoke(toggles, extends);
    }

    private static bool IsDown(VirtualKey key) =>
        Microsoft.UI.Input.InputKeyboardSource.GetKeyStateForCurrentThread(key).HasFlag(Windows.UI.Core.CoreVirtualKeyStates.Down);

    /// <summary>Whether something in the row takes the click: a button, a switch, or a view with a tap gesture.</summary>
    private bool IsInControl(object source)
    {
        for (var at = source as DependencyObject; at is not null && !ReferenceEquals(at, this); at = VisualTreeHelper.GetParent(at))
        {
            if (at is Control or TepTapGestureHost { Count: 1 }) return true; // a double click is something else
        }
        return false;
    }

    private void Paint()
    {
        _indicator.Visibility = _isSelected ? Visibility.Visible : Visibility.Collapsed;
        Background = !IsEnabled || !(_isSelected || _isHovered || _isPressed)
            ? new SolidColorBrush(Microsoft.UI.Colors.Transparent) // which can still be clicked
            : TepWinUIRenderer.ThemeBrush(_isPressed ? "SubtleFillColorTertiaryBrush" : "SubtleFillColorSecondaryBrush");
    }

    protected override AutomationPeer OnCreateAutomationPeer() => new Peer(this);

    private sealed class Peer(TepListRow owner) : FrameworkElementAutomationPeer(owner), ISelectionItemProvider
    {
        protected override AutomationControlType GetAutomationControlTypeCore() => AutomationControlType.ListItem;
        protected override string GetClassNameCore() => nameof(TepListRow);
        protected override bool IsEnabledCore() => owner.IsEnabled;

        protected override string GetNameCore() =>
            base.GetNameCore() is { Length: > 0 } name ? name : owner._view is { } view ? string.Join(", ", Texts(view)) : "";

        private static IEnumerable<string> Texts(DependencyObject at)
        {
            if (at is UIElement { Visibility: Visibility.Collapsed } || AutomationProperties.GetAccessibilityView(at) == AccessibilityView.Raw) return [];
            var name = AutomationProperties.GetName(at);
            if (name.Length == 0 && at is TextBlock or RichTextBlock) name = CreatePeerForElement((UIElement)at)?.GetName() ?? "";
            return name.Length > 0 ? [name]
                : Enumerable.Range(0, VisualTreeHelper.GetChildrenCount(at)).SelectMany(i => Texts(VisualTreeHelper.GetChild(at, i)));
        }

        protected override object? GetPatternCore(PatternInterface pattern) =>
            pattern == PatternInterface.SelectionItem ? this : base.GetPatternCore(pattern);

        public bool IsSelected => owner._isSelected;
        public IRawElementProviderSimple? SelectionContainer => null;
        public void Select() => owner.Choose(toggles: false, extends: false);
        public void AddToSelection() { if (!owner._isSelected) owner.Choose(toggles: true, extends: false); }
        public void RemoveFromSelection() { if (owner._isSelected) owner.Choose(toggles: true, extends: false); }
    }
}
