using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>
/// Where views are in their window, for <c>GeometryProxy.frame(in:)</c> and <c>.coordinateSpace</c>.
/// Only the views that something asks about are looked at, after a layout and as a scroll view
/// around them scrolls. What moved goes to the app together with the sizes.
/// </summary>
public sealed partial class TepWinUIRenderer
{
    /// <summary>The views asked about, with the place that the app has.</summary>
    private readonly Dictionary<ulong, Point?> _positioned = new();
    private FrameworkElement? _layoutRoot;
    private static readonly System.Runtime.CompilerServices.ConditionalWeakTable<ScrollViewer, object> _followed = new();

    private void SyncPositioned(TepWinUIWidgetNode node)
    {
        if (!node.ReportsPosition) _positioned.Remove(node.Handle);
        else _positioned.TryAdd(node.Handle, null);
    }

    private void SyncPositionReports()
    {
        // The event is raised after any layout in the window, whichever element it is asked of.
        var root = _positioned.Count > 0 ? CurrentRootElement as FrameworkElement : null;
        if (!ReferenceEquals(root, _layoutRoot))
        {
            if (_layoutRoot is not null) _layoutRoot.LayoutUpdated -= OnLayoutUpdated;
            if (root is not null) root.LayoutUpdated += OnLayoutUpdated;
            _layoutRoot = root;
        }
        if (_positioned.ContainsValue(null)) QueuePositionReport();
    }

    private void OnLayoutUpdated(object? sender, object e) => QueuePositionReport();

    private void QueuePositionReport()
    {
        if (_sizeFlushQueued || _layoutRoot is not { } root || MovedViews().Count == 0) return;
        _sizeFlushQueued = true;
        root.DispatcherQueue.TryEnqueue(Microsoft.UI.Dispatching.DispatcherQueuePriority.Low, FlushSizes);
    }

    /// <summary>The views that are not where the app has them.</summary>
    private List<(ulong Handle, double X, double Y)> MovedViews()
    {
        var moved = new List<(ulong, double, double)>();
        foreach (var (handle, sent) in _positioned)
        {
            if (!_elements.TryGetValue(handle, out var element) || element is not FrameworkElement { IsLoaded: true } view) continue;
            if (sent is null) FollowScrolling(view);
            var place = view.TransformToVisual(null).TransformPoint(default);
            if (sent is { } old && Math.Abs(old.X - place.X) < 0.25 && Math.Abs(old.Y - place.Y) < 0.25) continue;
            moved.Add((handle, place.X, place.Y));
        }
        return moved;
    }

    /// <summary>Scrolling is no layout, so the scroll views around a view tell of it.</summary>
    private void FollowScrolling(FrameworkElement view)
    {
        for (DependencyObject? at = VisualTreeHelper.GetParent(view); at is not null; at = VisualTreeHelper.GetParent(at))
        {
            if (at is not ScrollViewer scroller || _followed.TryGetValue(scroller, out _)) continue;
            _followed.Add(scroller, scroller);
            scroller.ViewChanged += (_, _) => QueuePositionReport();
        }
    }
}
