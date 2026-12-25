using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Automation.Provider;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;

namespace TepWinUI.Host;

/// <summary>
/// Container for a SwiftUI <c>onTapGesture</c>. Hit-testable over its whole area, and exposed to
/// UI Automation as an invokable button (as SwiftUI does for accessibility), so Narrator, keyboard
/// automation, and UI tests can activate it.
/// </summary>
public sealed class TepTapGestureHost : Grid
{
    private readonly Action _onTap;
    private int _clicks;
    private long _lastClick;

    public TepTapGestureHost(Action onTap)
    {
        _onTap = onTap;
        Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent); // transparent but hit-testable
    }

    /// <summary>How many clicks in a row the gesture takes.</summary>
    public int Count { get; set; } = 1;

    public void Activate() => _onTap();

    /// <summary>
    /// Whether this click is the one that the gesture waits for. WinUI reports the second of two
    /// quick clicks only as a double tap, so both events come here. A double tap is one also when the
    /// app took long over the first click, so that this comes late.
    /// </summary>
    public bool Completes(bool isDoubleTap)
    {
        var now = Environment.TickCount64;
        _clicks = isDoubleTap ? Math.Max(_clicks + 1, 2) : now - _lastClick <= GetDoubleClickTime() ? _clicks + 1 : 1;
        _lastClick = now;
        if (_clicks < Count) return false;
        _clicks = 0;
        return true;
    }

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    private static extern uint GetDoubleClickTime();

    /// <summary>A default <c>.accessibilityAction</c>, which a screen reader runs instead of the tap.</summary>
    public Action? SpokenAction { get; set; }

    protected override AutomationPeer OnCreateAutomationPeer() => new TapGesturePeer(this);

    private sealed class TapGesturePeer(TepTapGestureHost owner)
        : FrameworkElementAutomationPeer(owner), IInvokeProvider
    {
        protected override AutomationControlType GetAutomationControlTypeCore() => AutomationControlType.Button;

        protected override string GetClassNameCore() => nameof(TepTapGestureHost);

        protected override object? GetPatternCore(PatternInterface patternInterface) =>
            patternInterface == PatternInterface.Invoke ? this : base.GetPatternCore(patternInterface);

        public void Invoke() => (owner.SpokenAction ?? owner.Activate)();
    }
}
