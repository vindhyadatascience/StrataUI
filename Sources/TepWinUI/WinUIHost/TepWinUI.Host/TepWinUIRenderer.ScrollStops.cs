using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;
using Windows.Foundation;

namespace TepWinUI.Host;

// .scrollTargetBehavior and .scrollIndicatorsFlash.
public sealed partial class TepWinUIRenderer
{
    private sealed class ScrollSnapping
    {
        public required TepWinUIWidgetNode Node;
        /// <summary>Where it stopped last.</summary>
        public double X, Y;
    }

    private readonly System.Runtime.CompilerServices.ConditionalWeakTable<ScrollViewer, ScrollSnapping> _scrollSnaps = new();

    private void SnapScroll(ScrollViewer scroller, TepWinUIWidgetNode node)
    {
        if (_scrollSnaps.TryGetValue(scroller, out var known))
        {
            known.Node = node;
            return;
        }
        if (node.ScrollSnap is null) return;
        var snap = new ScrollSnapping { Node = node, X = scroller.HorizontalOffset, Y = scroller.VerticalOffset };
        _scrollSnaps.Add(scroller, snap);
        // The next notch of a wheel comes a moment after the last one has moved the content.
        var rest = scroller.DispatcherQueue.CreateTimer();
        (rest.Interval, rest.IsRepeating) = (TimeSpan.FromMilliseconds(120), false);
        rest.Tick += (_, _) => GoToStop(scroller, snap);
        scroller.ViewChanged += (_, e) =>
        {
            rest.Stop();
            if (!e.IsIntermediate) rest.Start();
        };
        scroller.Unloaded += (_, _) => rest.Stop();
    }

    private void GoToStop(ScrollViewer scroller, ScrollSnapping snap)
    {
        if (snap.Node.ScrollSnap is not { } kind || scroller.XamlRoot is null) return;
        var (x, y) = (scroller.HorizontalOffset, scroller.VerticalOffset);
        IEnumerable<double> across, down;
        if (kind == "paging")
        {
            across = ScrollStops.Pages(scroller.ViewportWidth, scroller.ScrollableWidth);
            down = ScrollStops.Pages(scroller.ViewportHeight, scroller.ScrollableHeight);
        }
        else
        {
            // As the store has it now: its rows can have changed since.
            var views = TargetBounds(scroller, _store.Nodes.GetValueOrDefault(snap.Node.Handle, snap.Node));
            var (atX, atY) = (snap.Node.ScrollSnapX ?? 0, snap.Node.ScrollSnapY ?? 0);
            across = views.Select(v => Math.Clamp(x + v.X + (v.Width - scroller.ViewportWidth) * atX, 0, scroller.ScrollableWidth));
            down = views.Select(v => Math.Clamp(y + v.Y + (v.Height - scroller.ViewportHeight) * atY, 0, scroller.ScrollableHeight));
        }
        snap.X = scroller.ScrollableWidth > 0 ? ScrollStops.Nearest(across, x, snap.X, snap.Node.ScrollSnapsByOne) ?? x : 0;
        snap.Y = scroller.ScrollableHeight > 0 ? ScrollStops.Nearest(down, y, snap.Y, snap.Node.ScrollSnapsByOne) ?? y : 0;
        if (Math.Abs(snap.X - x) >= 1 || Math.Abs(snap.Y - y) >= 1) scroller.ChangeView(snap.X, snap.Y, null);
    }

    /// <summary>Where the views in the .scrollTargetLayout are in what shows of the scroll view, with their padding.</summary>
    private List<Rect> TargetBounds(ScrollViewer scroller, TepWinUIWidgetNode node)
    {
        var bounds = new List<Rect>();
        if (scroller.Content is not UIElement content || VisualTreeHelper.GetParent(content) is not UIElement viewport) return bounds;
        if (TargetLayoutIn(node, 0) is not { } layout) return bounds;
        foreach (var handle in layout.SafeChildren)
        {
            if (_lazyPlaceholders.ContainsKey(handle)) continue; // rows that aren't built
            if (!_elements.TryGetValue(handle, out var view) || view is not FrameworkElement { XamlRoot: not null } element) continue;
            var pad = element.Margin;
            bounds.Add(element.TransformToVisual(viewport).TransformBounds(new Rect(
                -pad.Left, -pad.Top,
                Math.Max(0, element.ActualWidth + pad.Left + pad.Right), Math.Max(0, element.ActualHeight + pad.Top + pad.Bottom))));
        }
        return bounds;
    }

    private TepWinUIWidgetNode? TargetLayoutIn(TepWinUIWidgetNode node, int depth)
    {
        if (node.IsScrollTargetLayout) return node;
        if (depth > 14) return null;
        foreach (var handle in node.SafeChildren)
        {
            // The views of a scroll view in this one aren't where this one stops.
            if (!_store.Nodes.TryGetValue(handle, out var child) || child.Kind == "scrollView") continue;
            if (TargetLayoutIn(child, depth + 1) is { } found) return found;
        }
        return null;
    }

    private sealed class ShownFlashes { public int Count; }

    private readonly System.Runtime.CompilerServices.ConditionalWeakTable<ScrollViewer, ShownFlashes> _shownFlashes = new();

    /// <summary>Shows the bars for a moment, as when the pointer moves over the scroll view.</summary>
    private void FlashBars(ScrollViewer scroller, int count)
    {
        var shown = _shownFlashes.GetOrCreateValue(scroller);
        if (shown.Count == count) return;
        shown.Count = count;
        if (count == 0) return;
        if (scroller.IsLoaded)
        {
            scroller.DispatcherQueue.TryEnqueue(DispatcherQueuePriority.Low, Show);
            return;
        }
        scroller.Loaded += OnLoaded;
        void OnLoaded(object sender, RoutedEventArgs e)
        {
            scroller.Loaded -= OnLoaded;
            scroller.DispatcherQueue.TryEnqueue(DispatcherQueuePriority.Low, Show);
        }

        void Show()
        {
            // Under the pointer, or if Windows always shows them, they are there already.
            if (BarState(scroller) is not (null or "NoIndicator")) return;
            if (!VisualStateManager.GoToState(scroller, "MouseIndicator", true)) return;
            var timer = scroller.DispatcherQueue.CreateTimer();
            (timer.Interval, timer.IsRepeating) = (TimeSpan.FromMilliseconds(700), false);
            timer.Tick += (_, _) => VisualStateManager.GoToState(scroller, "NoIndicator", true);
            timer.Start();
        }
    }

    /// <summary>How the template of a scroll view shows its bars now.</summary>
    internal static string? BarState(ScrollViewer scroller) =>
        VisualTreeHelper.GetChildrenCount(scroller) > 0 && VisualTreeHelper.GetChild(scroller, 0) is FrameworkElement root
            ? VisualStateManager.GetVisualStateGroups(root).FirstOrDefault(g => g.Name == "ScrollingIndicatorStates")?.CurrentState?.Name
            : null;
}
