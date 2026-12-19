using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Automation.Provider;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;

namespace StrataWinUI.Host;

/// <summary>
/// Container for a SwiftUI <c>onTapGesture</c>. Hit-testable over its whole area, and exposed to
/// UI Automation as an invokable button (as SwiftUI does for accessibility), so Narrator, keyboard
/// automation, and UI tests can activate it.
/// </summary>
public sealed class StrataTapGestureHost : Grid
{
    private readonly Action _onTap;

    public StrataTapGestureHost(Action onTap)
    {
        _onTap = onTap;
        Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent); // transparent but hit-testable
    }

    public void Activate() => _onTap();

    protected override AutomationPeer OnCreateAutomationPeer() => new TapGesturePeer(this);

    private sealed class TapGesturePeer(StrataTapGestureHost owner)
        : FrameworkElementAutomationPeer(owner), IInvokeProvider
    {
        protected override AutomationControlType GetAutomationControlTypeCore() => AutomationControlType.Button;

        protected override string GetClassNameCore() => nameof(StrataTapGestureHost);

        protected override object? GetPatternCore(PatternInterface patternInterface) =>
            patternInterface == PatternInterface.Invoke ? this : base.GetPatternCore(patternInterface);

        public void Invoke() => owner.Activate();
    }
}
