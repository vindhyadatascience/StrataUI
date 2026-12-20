using Microsoft.UI.Input;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;
using Windows.System;

namespace TepWinUI.Host;

/// <summary>
/// SwiftUI <c>Table</c> (strata-637.3, 637.17): a header of column titles (click to sort, right-click
/// for the column menu when the table has <c>columnCustomization:</c>) over rows that scroll. Swift
/// materializes only a window of rows; the host scrolls over the whole table (spacers above and below
/// the window) and asks for the window to move as it scrolls ("window:&lt;first row&gt;"). Arrow keys,
/// Home/End and Page Up/Down move the selection ("select:&lt;row&gt;"); Space or Enter toggles the
/// focused row. Cases <c>table.*</c> in docs/conformance/grids.md.
/// </summary>
public sealed partial class TepWinUIRenderer
{
    private sealed class TableParts(Grid root, Grid header, ScrollViewer scroller, StackPanel rows)
    {
        public Grid Root { get; } = root;
        public Grid Header { get; } = header;
        public ScrollViewer Scroller { get; } = scroller;
        public StackPanel Rows { get; } = rows;
        /// <summary>Height of one row, measured from the materialized rows (an estimate until then).</summary>
        public double RowHeight { get; set; } = 33;
        public int Total { get; set; }
        public int WindowStart { get; set; }
        public int WindowEnd { get; set; }
        /// <summary>The window start last asked of Swift, so a scroll asks once.</summary>
        public int? RequestedStart { get; set; }
        /// <summary>The row (index in the whole table) that has keyboard focus, to restore after re-renders.</summary>
        public int? FocusRow { get; set; }
        public string HeaderSignature { get; set; } = "";
    }

    private readonly Dictionary<ulong, TableParts> _tables = new();

    private UIElement CreateTable(ulong handle)
    {
        var header = new Grid { Padding = new Thickness(8, 4, 8, 4), ColumnSpacing = 8 };
        var rows = new StackPanel { Orientation = Orientation.Vertical, TabFocusNavigation = KeyboardNavigationMode.Once };
        var scroller = new ScrollViewer
        {
            Content = rows,
            HorizontalScrollMode = ScrollMode.Disabled,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
        };
        var root = new Grid();
        root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        root.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
        root.Children.Add(header);
        Grid.SetRow(scroller, 1);
        root.Children.Add(scroller);

        var parts = new TableParts(root, header, scroller, rows);
        _tables[handle] = parts;
        scroller.ViewChanged += (_, _) => RequestTableWindow(handle, parts);
        scroller.SizeChanged += (_, _) => RequestTableWindow(handle, parts);
        // Rows handle the keys before the ScrollViewer would scroll with them.
        rows.KeyDown += (_, e) => OnTableKeyDown(handle, parts, e);
        return root;
    }

    private void LayoutTable(TepWinUIWidgetNode node, TableParts parts)
    {
        var titles = node.ColumnTitles ?? Array.Empty<string>();
        var widths = node.TableColumnWidths ?? Array.Empty<double>();
        var minWidths = node.TableColumnMinWidths ?? Array.Empty<double>();
        var handle = node.Handle;

        var signature = string.Join("\u001f", titles) + "|" + string.Join(",", widths) + "|" + node.SortColumnIndex + node.SortAscending +
                        "|" + string.Join(",", node.TableColumnIDs ?? Array.Empty<string>()) + string.Join(",", node.TableColumnShown ?? Array.Empty<bool>());
        if (signature != parts.HeaderSignature)
        {
            parts.HeaderSignature = signature;
            SetTableColumns(parts.Header, widths, minWidths, titles.Count);
            parts.Header.Children.Clear();
            for (var i = 0; i < titles.Count; i++)
            {
                var index = i;
                var label = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 4 };
                label.Children.Add(new TextBlock { Text = titles[i], FontWeight = Microsoft.UI.Text.FontWeights.SemiBold });
                if (node.SortColumnIndex == i)
                {
                    label.Children.Add(new FontIcon
                    {
                        FontFamily = SegoeIcons,
                        Glyph = node.SortAscending == false ? "\uE70D" : "\uE70E", // ChevronDown / ChevronUp
                        FontSize = 10,
                    });
                }
                var button = new Button
                {
                    Content = label,
                    HorizontalAlignment = HorizontalAlignment.Stretch,
                    HorizontalContentAlignment = HorizontalAlignment.Left,
                    Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent),
                    BorderThickness = new Thickness(0),
                    Padding = new Thickness(0, 4, 0, 4),
                };
                Microsoft.UI.Xaml.Automation.AutomationProperties.SetName(button, titles[i]);
                button.Click += (_, _) => _events.SendDoubleChanged(handle, index); // toggles the sort
                Grid.SetColumn(button, i);
                parts.Header.Children.Add(button);
            }
            parts.Header.ContextFlyout = ColumnMenu(node);
        }

        // Spacers stand in for the rows outside the window, so the scroll range is the whole table.
        parts.Total = node.TotalRowCount ?? node.SafeChildren.Count;
        parts.WindowStart = node.VisibleRowStart ?? 0;
        parts.WindowEnd = node.VisibleRowEnd ?? parts.WindowStart + node.SafeChildren.Count;
        if (parts.RequestedStart == parts.WindowStart) parts.RequestedStart = null;
        var measured = node.SafeChildren
            .Select(h => _elements.TryGetValue(h, out var e) ? (e as FrameworkElement)?.ActualHeight ?? 0 : 0)
            .Where(h => h > 0)
            .DefaultIfEmpty(0)
            .Average();
        if (measured > 0) parts.RowHeight = measured;
        UpdateTableSpacers(parts);

        var separator = ThemeBrush("DividerStrokeColorDefaultBrush");
        for (var r = 0; r < node.SafeChildren.Count; r++)
        {
            var rowHandle = node.SafeChildren[r];
            if (!_store.Nodes.TryGetValue(rowHandle, out var row) ||
                !_elements.TryGetValue(rowHandle, out var rowEl) || rowEl is not TepTapGestureHost rowGrid) continue;
            SetTableColumns(rowGrid, widths, minWidths, titles.Count);
            rowGrid.Background = row.IsSelected
                ? ThemeBrush("SubtleFillColorSecondaryBrush")
                : new SolidColorBrush(Microsoft.UI.Colors.Transparent); // still hit-testable
            rowGrid.BorderBrush = separator;
            rowGrid.Tag = parts.WindowStart + r; // its row in the whole table
            for (var i = 0; i < row.SafeChildren.Count; i++)
            {
                if (!_elements.TryGetValue(row.SafeChildren[i], out var cellEl) || cellEl is not FrameworkElement cell) continue;
                Grid.SetColumn(cell, Math.Min(i, Math.Max(0, titles.Count - 1)));
                cell.HorizontalAlignment = IsGreedy(row.SafeChildren[i], horizontal: true)
                    ? HorizontalAlignment.Stretch
                    : HorizontalAlignment.Left; // table cells are leading-aligned
                cell.VerticalAlignment = VerticalAlignment.Center;
            }
            if (parts.FocusRow == parts.WindowStart + r && rowGrid.FocusState == FocusState.Unfocused &&
                parts.Root.XamlRoot is { } xamlRoot && FocusManager.GetFocusedElement(xamlRoot) is DependencyObject focused &&
                IsWithin(focused, parts.Rows))
            {
                rowGrid.Focus(FocusState.Keyboard); // the focused row was re-rendered: keep focus on it
            }
        }
    }

    private static bool IsWithin(DependencyObject element, DependencyObject ancestor)
    {
        for (var e = element; e is not null; e = VisualTreeHelper.GetParent(e))
        {
            if (ReferenceEquals(e, ancestor)) return true;
        }
        return false;
    }

    private static void UpdateTableSpacers(TableParts parts)
    {
        parts.Rows.Padding = new Thickness(
            0,
            parts.WindowStart * parts.RowHeight,
            0,
            Math.Max(0, parts.Total - parts.WindowEnd) * parts.RowHeight);
    }

    /// <summary>
    /// When the rows in view come near the edge of the materialized window, asks Swift to move the
    /// window so that the rows in view sit in its middle.
    /// </summary>
    private void RequestTableWindow(ulong handle, TableParts parts)
    {
        var size = parts.WindowEnd - parts.WindowStart;
        if (size <= 0 || size >= parts.Total || parts.RowHeight <= 0) return;
        var first = (int)Math.Floor(parts.Scroller.VerticalOffset / parts.RowHeight);
        var inView = (int)Math.Ceiling(parts.Scroller.ViewportHeight / parts.RowHeight);
        var last = first + inView;
        var margin = Math.Max(2, size / 8);
        var nearStart = parts.WindowStart > 0 && first < parts.WindowStart + margin;
        var nearEnd = parts.WindowEnd < parts.Total && last > parts.WindowEnd - margin;
        if (!nearStart && !nearEnd) return;
        var start = Math.Clamp(first - (size - inView) / 2, 0, parts.Total - size);
        if (start == parts.WindowStart || start == parts.RequestedStart) return;
        parts.RequestedStart = start;
        _events.SendTextChanged(handle, $"window:{start}");
    }

    private void OnTableKeyDown(ulong handle, TableParts parts, KeyRoutedEventArgs e)
    {
        if (!_store.Nodes.TryGetValue(handle, out var node) || parts.Total == 0) return;
        var focusedRow = (e.OriginalSource as DependencyObject) is { } source
            ? Ancestors(source).OfType<TepTapGestureHost>().FirstOrDefault(r => r.Parent == parts.Rows)
            : null;
        if (e.Key is VirtualKey.Space or VirtualKey.Enter)
        {
            if (focusedRow is null) return;
            focusedRow.Activate(); // selects it (toggles it in a multiple-selection table)
            e.Handled = true;
            return;
        }

        var current = focusedRow?.Tag as int? ?? SelectedTableRow(node, parts) ?? -1;
        var page = Math.Max(1, (int)(parts.Scroller.ViewportHeight / parts.RowHeight) - 1);
        int? target = e.Key switch
        {
            VirtualKey.Down => current + 1,
            VirtualKey.Up => current < 0 ? 0 : current - 1,
            VirtualKey.Home => 0,
            VirtualKey.End => parts.Total - 1,
            VirtualKey.PageDown => current + page,
            VirtualKey.PageUp => current - page,
            _ => null,
        };
        if (target is null) return;
        e.Handled = true;
        var row = Math.Clamp(target.Value, 0, parts.Total - 1);
        var extend = InputKeyboardSource.GetKeyStateForCurrentThread(VirtualKey.Shift).HasFlag(Windows.UI.Core.CoreVirtualKeyStates.Down) ||
                     InputKeyboardSource.GetKeyStateForCurrentThread(VirtualKey.Control).HasFlag(Windows.UI.Core.CoreVirtualKeyStates.Down);
        parts.FocusRow = row;
        ScrollTableRowIntoView(parts, row);
        if (node.TableSelectionMode is not null && !extend)
        {
            _events.SendTextChanged(handle, $"select:{row}");
        }
        FocusTableRow(parts, row);
    }

    private static IEnumerable<DependencyObject> Ancestors(DependencyObject start)
    {
        for (var e = start; e is not null; e = VisualTreeHelper.GetParent(e)) yield return e;
    }

    private int? SelectedTableRow(TepWinUIWidgetNode node, TableParts parts)
    {
        for (var r = 0; r < node.SafeChildren.Count; r++)
        {
            if (_store.Nodes.TryGetValue(node.SafeChildren[r], out var row) && row.IsSelected) return parts.WindowStart + r;
        }
        return null;
    }

    private static void ScrollTableRowIntoView(TableParts parts, int row)
    {
        var top = row * parts.RowHeight;
        var bottom = top + parts.RowHeight;
        var offset = parts.Scroller.VerticalOffset;
        if (top < offset) parts.Scroller.ChangeView(null, top, null, disableAnimation: true);
        else if (bottom > offset + parts.Scroller.ViewportHeight)
            parts.Scroller.ChangeView(null, bottom - parts.Scroller.ViewportHeight, null, disableAnimation: true);
    }

    private static void FocusTableRow(TableParts parts, int row)
    {
        var rowEl = parts.Rows.Children.OfType<TepTapGestureHost>().FirstOrDefault(r => r.Tag is int i && i == row);
        rowEl?.Focus(FocusState.Keyboard); // a row outside the window takes focus once it is materialized
    }

    /// <summary>Right-click on the header: one check item per customizable column (columnCustomization:).</summary>
    private MenuFlyout? ColumnMenu(TepWinUIWidgetNode node)
    {
        if (node.TableColumnIDs is not { Count: > 0 } ids) return null;
        var menu = new MenuFlyout();
        var handle = node.Handle;
        for (var i = 0; i < ids.Count; i++)
        {
            var id = ids[i];
            var item = new ToggleMenuFlyoutItem
            {
                Text = node.TableColumnTitles?.ElementAtOrDefault(i) ?? id,
                IsChecked = node.TableColumnShown?.ElementAtOrDefault(i) ?? true,
            };
            item.Click += (_, _) => _events.SendTextChanged(handle, $"column:{id}");
            menu.Items.Add(item);
        }
        return menu;
    }

    /// <summary>Columns with a .width are that wide; the others share the free width (at least their min).</summary>
    private static void SetTableColumns(Grid grid, IReadOnlyList<double> widths, IReadOnlyList<double> minWidths, int count)
    {
        count = Math.Max(1, count);
        var same = grid.ColumnDefinitions.Count == count;
        for (var i = 0; same && i < count; i++)
        {
            var w = widths.ElementAtOrDefault(i);
            var def = grid.ColumnDefinitions[i];
            same = w > 0 ? def.Width.IsAbsolute && def.Width.Value == w : def.Width.IsStar && def.MinWidth == minWidths.ElementAtOrDefault(i);
        }
        if (same) return;
        grid.ColumnDefinitions.Clear();
        for (var i = 0; i < count; i++)
        {
            var w = widths.ElementAtOrDefault(i);
            grid.ColumnDefinitions.Add(w > 0
                ? new ColumnDefinition { Width = new GridLength(w) }
                : new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star), MinWidth = minWidths.ElementAtOrDefault(i) });
        }
    }

    private UIElement CreateTableRow(ulong handle)
    {
        // Clicking (or invoking, via UI Automation) a row selects it; rows take keyboard focus.
        var row = new TepTapGestureHost(() => _events.SendClick(handle))
        {
            Padding = new Thickness(8, 6, 8, 6),
            ColumnSpacing = 8,
            BorderThickness = new Thickness(0, 0, 0, 1), // row separator
            IsTabStop = true,
            UseSystemFocusVisuals = true,
        };
        row.Tapped += (_, _) =>
        {
            row.Focus(FocusState.Pointer);
            row.Activate();
        };
        return row;
    }
}
