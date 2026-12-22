using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Windows.Foundation;

namespace TepWinUI.Host;

// ScrollViewReader.scrollTo and .scrollPosition: the app says which widget to show.
public sealed partial class TepWinUIRenderer
{
    private readonly List<(ulong Handle, double? X, double? Y)> _pendingScrolls = new();

    /// <summary>After a batch, in which the widget to scroll to may have been made.</summary>
    private void PerformScrolls()
    {
        if (_pendingScrolls.Count == 0) return;
        var scrolls = _pendingScrolls.ToList();
        _pendingScrolls.Clear();
        foreach (var (handle, x, y) in scrolls)
        {
            if (!_elements.TryGetValue(handle, out var target) || target is not FrameworkElement element) continue;
            if (!element.IsLoaded && element.XamlRoot is null)
            {
                // Asked for before the first layout (.onAppear).
                element.Loaded += OnLoaded;
                void OnLoaded(object sender, RoutedEventArgs e)
                {
                    element.Loaded -= OnLoaded;
                    element.DispatcherQueue.TryEnqueue(() => ScrollTo(element, x, y, animated: false));
                }
                continue;
            }
            ScrollTo(element, x, y, animated: _store.BatchAnimationName is not null);
        }
    }

    private void ScrollTo(FrameworkElement element, double? x, double? y, bool animated)
    {
        element.UpdateLayout();
        if (LazyPanelAround(element) is not { } panel)
        {
            ScrollIntoView(element, x, y, animated);
            return;
        }
        // Measures the rows just built, so the space before them has its height before the list
        // scrolls. It jumps: the rows on the way there are not built.
        foreach (var group in _lazyPlaceholders.Values.Where(p => ReferenceEquals(p.Element.Parent, panel)).GroupBy(p => p.Rows.Group).ToList())
        {
            LayOutLazyRows(panel, group.FirstOrDefault(p => p.Rows.IsLeading).Element, group.FirstOrDefault(p => !p.Rows.IsLeading).Element, group.First().Rows);
        }
        ScrollIntoView(element, x, y, animated: false);
        // The list then builds the rows around it, which are not all as tall as estimated.
        element.DispatcherQueue.TryEnqueue(DispatcherQueuePriority.Low, () =>
        {
            if (element.XamlRoot is not null) ScrollIntoView(element, x, y, animated: false);
        });
    }

    /// <summary>The panel of a lazily built list that the element is in, if any.</summary>
    private Panel? LazyPanelAround(DependencyObject element)
    {
        if (_lazyPlaceholders.Count == 0) return null;
        for (var at = VisualTreeHelper.GetParent(element); at is not null; at = VisualTreeHelper.GetParent(at))
        {
            if (at is Panel panel && _lazyPlaceholders.Values.Any(p => ReferenceEquals(p.Element.Parent, panel))) return panel;
        }
        return null;
    }

    /// <summary>Scrolls every scroll view around the element, from the inside out.</summary>
    private static void ScrollIntoView(FrameworkElement element, double? x, double? y, bool animated)
    {
        element.UpdateLayout();
        // Where the element is once the scrolling so far has ended.
        var pending = new Point();
        for (var at = VisualTreeHelper.GetParent(element); at is not null; at = VisualTreeHelper.GetParent(at))
        {
            if (at is not ScrollViewer { Content: UIElement content } scroller || VisualTreeHelper.GetParent(content) is not UIElement viewport) continue;
            // A view's padding is its element's margin.
            var pad = element.Margin;
            var bounds = element.TransformToVisual(viewport).TransformBounds(new Rect(
                -pad.Left, -pad.Top,
                Math.Max(0, element.ActualWidth + pad.Left + pad.Right), Math.Max(0, element.ActualHeight + pad.Top + pad.Bottom)));
            var left = Offset(scroller.HorizontalOffset, bounds.X + pending.X, bounds.Width, scroller.ViewportWidth, scroller.ScrollableWidth, x);
            var top = Offset(scroller.VerticalOffset, bounds.Y + pending.Y, bounds.Height, scroller.ViewportHeight, scroller.ScrollableHeight, y);
            pending = new Point(pending.X + scroller.HorizontalOffset - left, pending.Y + scroller.VerticalOffset - top);
            scroller.ChangeView(left, top, null, disableAnimation: !animated);
        }
        if (!animated) element.UpdateLayout();

        static double Offset(double current, double start, double length, double viewport, double scrollable, double? anchor)
        {
            var wanted = anchor is double a ? current + start + a * (length - viewport)
                : start < 0 || length > viewport ? current + start
                : start + length > viewport ? current + start + length - viewport
                : current;
            return Math.Clamp(wanted, 0, Math.Max(0, scrollable));
        }
    }
}
