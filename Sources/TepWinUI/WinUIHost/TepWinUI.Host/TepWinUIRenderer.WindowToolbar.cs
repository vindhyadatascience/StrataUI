using Microsoft.UI.Xaml;
using TepWinUI.Core;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    /// <summary>Raised when <c>.toolbar(.hidden, for: .windowToolbar)</c> comes into or leaves the window.</summary>
    public event Action<bool>? WindowToolbarHiddenChanged;

    private bool _windowToolbarHidden;
    private readonly Dictionary<ulong, FrameworkElement> _behindTitleBar = new();

    /// <summary>
    /// While the window's title bar is hidden, views that ignore the top safe area run up behind
    /// it. Everything else stays where it is, so nothing moves when the title bar comes back.
    /// </summary>
    private void SyncWindowToolbar()
    {
        var hidden = _store.Nodes.Values.Any(n => n.HidesWindowToolbar);
        if (hidden || _windowToolbarHidden)
        {
            var reaching = new Dictionary<ulong, FrameworkElement>();
            if (hidden && _store.RootHandle is ulong root) CollectTopEdgeViews(root, reaching);
            foreach (var (handle, element) in _behindTitleBar)
            {
                if (!reaching.TryGetValue(handle, out var now) || !ReferenceEquals(now, element)) SetTopMargin(element, 0);
            }
            foreach (var element in reaching.Values) SetTopMargin(element, -TepWinUIWindow.TitleBarHeight);
            _behindTitleBar.Clear();
            foreach (var (handle, element) in reaching) _behindTitleBar[handle] = element;
        }
        if (hidden == _windowToolbarHidden) return;
        _windowToolbarHidden = hidden;
        WindowToolbarHiddenChanged?.Invoke(hidden);
    }

    /// <summary>
    /// Raised when the tabs of <c>.windowTabs</c> change, with null when they are gone. The actions
    /// send what a person wants to do with them.
    /// </summary>
    public event Action<TepWinUIWindowTabs?, Action<string>, Action>? WindowTabsChanged;

    private TepWinUIWindowTabs? _windowTabs;

    private void SyncWindowTabs()
    {
        var node = _store.Nodes.Values.FirstOrDefault(n => n.WindowTabs is not null);
        if (ReferenceEquals(node?.WindowTabs, _windowTabs)) return;
        _windowTabs = node?.WindowTabs;
        var handle = node?.Handle ?? 0;
        WindowTabsChanged?.Invoke(_windowTabs, wish => _events.SendTextChanged(handle, wish), () => _events.SendClick(handle));
    }

    /// <summary>The outermost views at the window's top edge that ignore the safe area there.</summary>
    private void CollectTopEdgeViews(ulong handle, Dictionary<ulong, FrameworkElement> into)
    {
        if (!_store.Nodes.TryGetValue(handle, out var node)) return;
        if (node.IgnoresTopSafeArea)
        {
            if (_elements.TryGetValue(handle, out var element) && element is FrameworkElement fe) into[handle] = fe;
            return;
        }
        if (node.Kind is "list" or "form" or "scrollView" or "table") return;
        // Below a stack's first view, the others don't touch the top edge.
        foreach (var child in node.Kind == "vStack" ? node.SafeChildren.Take(1) : node.SafeChildren) CollectTopEdgeViews(child, into);
    }

    private static void SetTopMargin(FrameworkElement element, double top)
    {
        var m = element.Margin;
        if (m.Top != top) element.Margin = new Thickness(m.Left, top, m.Right, m.Bottom);
    }
}
