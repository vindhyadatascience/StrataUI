using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using TepWinUI.Core;
using Windows.Foundation;

namespace TepWinUI.Host;

// Long lists: the app builds the rows near the viewport, and a placeholder before and after them
// takes the height of the rest (TepWinUI.Core/LazyRows.cs decides which rows are needed).
public sealed partial class TepWinUIRenderer
{
    private const double UnmeasuredRowPitch = 44;
    /// <summary>Up to here a list builds its first rows, and then all of them (<c>LazyRowsSpan.isOfShortSection</c> in Swift).</summary>
    private const int ShortSection = 60;

    private readonly Dictionary<ulong, (TepLazyRows Rows, FrameworkElement Element)> _lazyPlaceholders = new();
    private readonly Dictionary<ulong, LazyRowHeights> _lazyRowHeights = new();
    private readonly System.Runtime.CompilerServices.ConditionalWeakTable<FrameworkElement, LazyViewport> _lazyViewports = new();
    private bool _lazyRowsQueued;

    private sealed class LazyViewport
    {
        public Rect Rect = Rect.Empty;
    }

    private FrameworkElement CreateLazyRowsPlaceholder(ulong handle)
    {
        var placeholder = new Border { IsHitTestVisible = false };
        // Its parent is not known until it is in the window.
        placeholder.Loaded += (_, _) =>
        {
            if (!_lazyPlaceholders.TryGetValue(handle, out var current) || placeholder.Parent is not FrameworkElement panel) return;
            SetPlaceholderHeight(current.Rows, placeholder);
            WatchLazyViewport(panel);
            QueueLazyRows(panel);
        };
        return placeholder;
    }

    private void SyncLazyRowsPlaceholder(ulong handle, TepLazyRows rows, FrameworkElement element)
    {
        _lazyPlaceholders[handle] = (rows, element);
        SetPlaceholderHeight(rows, element);
    }

    private void SetPlaceholderHeight(TepLazyRows rows, FrameworkElement element)
    {
        var rowsHeight = _lazyRowHeights.TryGetValue(rows.Group, out var known) && known.Total == rows.Total
            ? known.Sum(rows.First, rows.Count)
            : rows.Count * UnmeasuredRowPitch;
        var height = Math.Max(0, rowsHeight - SpacingOf(element.Parent));
        if (double.IsNaN(element.Height) || Math.Abs(element.Height - height) > 0.5) element.Height = height;
    }

    private static double SpacingOf(DependencyObject? panel) => panel switch
    {
        StackPanel stack => stack.Spacing,
        TepStackLayoutPanel stack => stack.Spacing,
        _ => 0,
    };

    /// <summary>After a batch: once its rows are laid out, checks whether the viewport needs others.</summary>
    private void SyncLazyRowsAfterLayout()
    {
        if (_lazyPlaceholders.Count == 0)
        {
            _lazyRowHeights.Clear();
            return;
        }
        QueueLazyRows(_lazyPlaceholders.Values.First().Element);
    }

    private void WatchLazyViewport(FrameworkElement panel)
    {
        if (_lazyViewports.TryGetValue(panel, out _)) return;
        var viewport = new LazyViewport();
        _lazyViewports.Add(panel, viewport);
        panel.EffectiveViewportChanged += (_, e) =>
        {
            viewport.Rect = e.EffectiveViewport;
            QueueLazyRows(panel);
        };
        panel.SizeChanged += (_, _) => QueueLazyRows(panel);
    }

    // Out of the layout pass, and once for all the scrolling since the last time.
    private void QueueLazyRows(FrameworkElement element)
    {
        if (_lazyRowsQueued) return;
        _lazyRowsQueued = element.DispatcherQueue.TryEnqueue(DispatcherQueuePriority.Low, SyncLazyRows);
    }

    private void SyncLazyRows()
    {
        _lazyRowsQueued = false;
        var lists = _lazyPlaceholders
            .GroupBy(p => p.Value.Rows.Group)
            .Select(g => (Handle: g.First().Key, Leading: g.Select(p => p.Value).FirstOrDefault(p => p.Rows.IsLeading).Element,
                Trailing: g.Select(p => p.Value).FirstOrDefault(p => !p.Rows.IsLeading).Element, g.First().Value.Rows))
            .ToList();
        foreach (var gone in _lazyRowHeights.Keys.Except(lists.Select(l => l.Rows.Group)).ToList()) _lazyRowHeights.Remove(gone);

        var needed = new List<(ulong Handle, int First, int End)>();
        foreach (var (handle, leading, trailing, rows) in lists)
        {
            if ((leading ?? trailing)?.Parent is not Panel panel || !_lazyViewports.TryGetValue(panel, out var viewport) || viewport.Rect.IsEmpty) continue;
            // Rows that just came are at 0 until they are laid out, which would put the viewport past the last one.
            panel.UpdateLayout();
            if (LayOutLazyRows(panel, leading, trailing, rows) is not { } geometry) continue;
            if (rows.Total <= ShortSection)
            {
                var page = viewport.Rect.Height;
                if (page > 0 && geometry.BuiltBottom < viewport.Rect.Bottom + page / 2 && panel.ActualHeight > viewport.Rect.Top - page / 2)
                    needed.Add((handle, 0, rows.Total));
                continue;
            }
            if (geometry.Needed(Math.Max(0, viewport.Rect.Top), Math.Min(panel.ActualHeight, viewport.Rect.Bottom), rows) is var (first, end))
                needed.Add((handle, first, end));
        }
        double grown = 0;
        ScrollViewer? grownIn = null;
        // Each request applies a batch, which can replace the placeholders the next one goes through.
        foreach (var (handle, first, end) in needed)
        {
            if (!_lazyPlaceholders.TryGetValue(handle, out var placeholder) || placeholder.Element.Parent is not Panel panel) continue;
            var viewportTop = _lazyViewports.TryGetValue(panel, out var viewport) ? viewport.Rect.Top : 0;
            // The topmost row in view stays where it is.
            var anchor = panel.Children.OfType<FrameworkElement>()
                .FirstOrDefault(e => e is not Border { IsHitTestVisible: false } && e.ActualOffset.Y + e.ActualHeight > viewportTop);
            var anchorTop = anchor?.ActualOffset.Y ?? 0;
            var height = panel.ActualHeight;
            _events.SendRowsNeeded(handle, first, end);
            if (anchor is null && viewportTop >= height)
            {
                // A section above the view: what is in view moves by as much as its rows are taller than was estimated.
                panel.UpdateLayout();
                grown += panel.ActualHeight - height;
                grownIn = ScrollerAround(panel);
            }
            if (anchor is not null && viewportTop > 0 && ReferenceEquals(anchor.Parent, panel))
                KeepInPlace(anchor, anchorTop, panel, placeholder.Rows.Group);
        }
        if (grownIn is not null && Math.Abs(grown) >= 0.5) grownIn.ChangeView(null, grownIn.VerticalOffset + grown, null, disableAnimation: true);
    }

    /// <summary>
    /// Rows built above <paramref name="anchor"/> are rarely as tall as was estimated. The
    /// placeholder above them makes up the difference, which leaves the scroll position (and any
    /// scrolling under way) alone; only near the top, where it has no room to, is the list scrolled.
    /// </summary>
    private void KeepInPlace(FrameworkElement anchor, double anchorTop, Panel panel, ulong group)
    {
        panel.UpdateLayout();
        var moved = anchor.ActualOffset.Y - anchorTop;
        if (Math.Abs(moved) < 0.5) return;
        var (rows, leading) = _lazyPlaceholders.Values.FirstOrDefault(p => p.Rows.Group == group && p.Rows.IsLeading);
        if (leading is not null && _lazyRowHeights.TryGetValue(group, out var heights) && heights.Total == rows.Total)
        {
            var height = leading.Height + SpacingOf(panel) - moved;
            moved = -heights.FitLeading(rows.Count, height);
            SetPlaceholderHeight(rows, leading);
            // Now, not with the next frame: the rows' positions may be read before that.
            panel.UpdateLayout();
            if (Math.Abs(moved) < 0.5) return;
        }
        if (ScrollerAround(panel) is { } scroller) scroller.ChangeView(null, scroller.VerticalOffset + moved, null, disableAnimation: true);
    }

    private static ScrollViewer? ScrollerAround(DependencyObject? element)
    {
        // By its bar: the mode is also off where the app has disabled scrolling.
        while (element is not null and not ScrollViewer { VerticalScrollBarVisibility: not ScrollBarVisibility.Disabled })
            element = Microsoft.UI.Xaml.Media.VisualTreeHelper.GetParent(element);
        return element as ScrollViewer;
    }

    /// <summary>Where the list's rows are, remembering their heights; null if they are not laid out.</summary>
    private LazyRowsGeometry? LayOutLazyRows(Panel panel, FrameworkElement? leading, FrameworkElement? trailing, TepLazyRows rows)
    {
        var index = panel.Children.IndexOf(leading ?? trailing);
        var firstBuilt = leading is not null ? index + 1 : index - rows.BuiltWidgets;
        var lastBuilt = firstBuilt + rows.BuiltWidgets - 1;
        if (rows.BuiltWidgets == 0 || firstBuilt < 0 || lastBuilt >= panel.Children.Count) return null;
        if (panel.Children[firstBuilt] is not FrameworkElement first || panel.Children[lastBuilt] is not FrameworkElement last) return null;
        var spacing = SpacingOf(panel);
        var top = first.ActualOffset.Y - first.Margin.Top;
        var bottom = last.ActualOffset.Y + last.ActualHeight + last.Margin.Bottom + spacing;
        if (bottom <= top || (trailing is not null && trailing.ActualOffset.Y < top)) return null; // not laid out yet

        var isNew = !_lazyRowHeights.TryGetValue(rows.Group, out var known) || known.Total != rows.Total || Math.Abs(known.Width - panel.ActualWidth) > 1;
        if (isNew) _lazyRowHeights[rows.Group] = known = new LazyRowHeights(rows.Total, panel.ActualWidth, (bottom - top) / rows.BuiltCount);
        // Which widgets make up a row is known when every row has as many.
        if (rows.BuiltWidgets % rows.BuiltCount == 0)
        {
            var perRow = rows.BuiltWidgets / rows.BuiltCount;
            double TopOf(int row) => row == rows.BuiltCount ? bottom
                : panel.Children[firstBuilt + row * perRow] is FrameworkElement e ? e.ActualOffset.Y - e.Margin.Top : bottom;
            for (var row = 0; row < rows.BuiltCount; row++) known![rows.BuiltFirst + row] = TopOf(row + 1) - TopOf(row);
        }
        if (isNew)
        {
            foreach (var (span, element) in _lazyPlaceholders.Values)
            {
                if (span.Group == rows.Group) SetPlaceholderHeight(span, element);
            }
        }
        return new LazyRowsGeometry(leading?.ActualOffset.Y ?? top, top, bottom, known!);
    }
}
