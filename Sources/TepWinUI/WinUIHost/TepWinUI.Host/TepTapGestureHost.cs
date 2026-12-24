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

    public TepTapGestureHost(Action onTap)
    {
        _onTap = onTap;
        Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent); // transparent but hit-testable
    }

    public void Activate() => _onTap();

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
