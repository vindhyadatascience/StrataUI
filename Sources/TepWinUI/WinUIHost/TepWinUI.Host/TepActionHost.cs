using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Automation.Provider;
using Microsoft.UI.Xaml.Controls;

namespace TepWinUI.Host;

/// <summary>
/// The element that UI Automation sees for a view with an <c>.accessibilityAction</c>: a screen
/// reader can press it or ask for its menu, which the view's own element (a shape, an image, a
/// text) does not allow. It is laid out like the view alone.
/// </summary>
internal sealed class TepActionHost : Grid
{
    public TepActionHost(UIElement view) => Children.Add(view);

    /// <summary>The default action, if the view has one.</summary>
    public Action? Press { get; set; }

    protected override AutomationPeer OnCreateAutomationPeer() => new Peer(this);

    private sealed class Peer(TepActionHost owner) : FrameworkElementAutomationPeer(owner), IInvokeProvider
    {
        private AutomationPeer? View => owner.Children is [var view] ? CreatePeerForElement(view) : null;

        protected override string GetClassNameCore() => nameof(TepActionHost);

        protected override string GetNameCore() =>
            base.GetNameCore() is { Length: > 0 } name ? name : View?.GetName() ?? "";

        // What is in a stack is read on its own. Of a single drawing or text this is the only element.
        protected override IList<AutomationPeer>? GetChildrenCore() =>
            owner.Children is [Panel] ? base.GetChildrenCore() : null;

        protected override object? GetPatternCore(PatternInterface pattern) =>
            pattern == PatternInterface.Invoke && owner.Press is not null ? this : base.GetPatternCore(pattern);

        public void Invoke() => owner.Press?.Invoke();
    }
}
