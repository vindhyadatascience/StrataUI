using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using StrataWinUI.Core;

namespace StrataWinUI.Host;

/// <summary>
/// SwiftUI <c>Grid</c> and <c>Table</c>.
///
/// A <c>Grid</c>'s cells live in its <c>GridRow</c>s, but columns must line up across rows, so
/// every cell is placed directly into one WinUI <see cref="Grid"/>: column widths are the widest
/// cell (Auto), or flexible (Star) when a cell in the column takes all offered width. A view that
/// isn't in a GridRow (e.g. a Divider) spans every column.
///
/// A <c>Table</c> gets a header row of column titles (click to sort; the sorted column shows an
/// arrow) above its rows; every row shares the same equal-width columns, so cells line up under
/// their headers. Clicking a row selects it.
/// </summary>
public sealed partial class StrataWinUIRenderer
{
    private readonly Dictionary<ulong, string> _gridSignatures = new();
    private readonly Dictionary<ulong, Grid> _tableHeaders = new();

    private void SyncGridsAndTables()
    {
        foreach (var node in _store.Nodes.Values)
        {
            switch (node.Kind)
            {
                case "grid" when _elements.TryGetValue(node.Handle, out var el) && el is Grid grid:
                    LayoutSwiftUIGrid(node, grid);
                    break;
                case "table" when _elements.TryGetValue(node.Handle, out var el) && el is Panel table:
                    LayoutTable(node, table);
                    break;
                case "lazyVGrid" or "lazyHGrid":
                    AlignLazyGridCells(node);
                    break;
            }
        }
    }

    private void LayoutSwiftUIGrid(StrataWinUIWidgetNode node, Grid grid)
    {
        // Rows of cell handles; a single-element row with spans == true is a full-width view.
        var rows = new List<(IReadOnlyList<ulong> cells, bool spans, StrataWinUIWidgetNode? row)>();
        foreach (var child in node.SafeChildren)
        {
            if (_store.Nodes.TryGetValue(child, out var c) && c.Kind == "gridRow")
                rows.Add((c.SafeChildren, false, c));
            else
                rows.Add((new[] { child }, true, null));
        }
        var columns = Math.Max(1, rows.Where(r => !r.spans).Select(r => r.cells.Count).DefaultIfEmpty(1).Max());

        var signature = string.Join(";", rows.Select(r => (r.spans ? "s" : "r") + string.Join(",", r.cells)));
        var placed = rows.SelectMany(r => r.cells).All(h =>
            _elements.TryGetValue(h, out var e) && e is FrameworkElement { Parent: var p } && p == grid);
        if (!placed || !_gridSignatures.TryGetValue(node.Handle, out var last) || last != signature)
        {
            grid.Children.Clear();
            // A GridRow's own panel is never shown, but it still owns the cells it was given; WinUI
            // reports Parent == null for children of a panel outside the tree, so empty it here.
            foreach (var (_, _, row) in rows)
            {
                if (row is not null && _elements.TryGetValue(row.Handle, out var rowEl) && rowEl is Panel rowPanel)
                    rowPanel.Children.Clear();
            }
            grid.RowDefinitions.Clear();
            grid.ColumnDefinitions.Clear();
            for (var r = 0; r < rows.Count; r++)
            {
                grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
                for (var i = 0; i < rows[r].cells.Count; i++)
                {
                    if (!_elements.TryGetValue(rows[r].cells[i], out var cell)) continue;
                    Detach(cell);
                    Grid.SetRow((FrameworkElement)cell, r);
                    Grid.SetColumn((FrameworkElement)cell, rows[r].spans ? 0 : i);
                    Grid.SetColumnSpan((FrameworkElement)cell, rows[r].spans ? columns : 1);
                    grid.Children.Add(cell);
                }
            }
            for (var c = 0; c < columns; c++)
            {
                var flexible = rows.Any(r => !r.spans && c < r.cells.Count && IsGreedy(r.cells[c], horizontal: true));
                grid.ColumnDefinitions.Add(new ColumnDefinition
                {
                    Width = flexible ? new GridLength(1, GridUnitType.Star) : GridLength.Auto,
                });
            }
            _gridSignatures[node.Handle] = signature;
        }

        grid.ColumnSpacing = node.GridHorizontalSpacing ?? node.Spacing;
        grid.RowSpacing = node.Spacing;
        foreach (var (cells, spans, row) in rows)
        {
            foreach (var h in cells)
            {
                if (!_elements.TryGetValue(h, out var e) || e is not FrameworkElement fe) continue;
                fe.HorizontalAlignment = IsGreedy(h, horizontal: true)
                    ? HorizontalAlignment.Stretch
                    : ToHorizontal(node.HorizontalAlignment);
                fe.VerticalAlignment = IsGreedy(h, horizontal: false)
                    ? VerticalAlignment.Stretch
                    : ToVertical(row?.VerticalAlignment ?? node.VerticalAlignment);
            }
        }
    }

    private void LayoutTable(StrataWinUIWidgetNode node, Panel table)
    {
        var titles = node.ColumnTitles ?? Array.Empty<string>();
        var columns = Math.Max(1, titles.Count);

        if (!_tableHeaders.TryGetValue(node.Handle, out var header))
        {
            // Same padding and column spacing as the rows, so titles sit over their cells.
            header = new Grid { Padding = new Thickness(8, 4, 8, 4), ColumnSpacing = 8 };
            _tableHeaders[node.Handle] = header;
        }
        SetEqualColumns(header, columns);
        header.Children.Clear();
        var handle = node.Handle;
        for (var i = 0; i < titles.Count; i++)
        {
            var index = i;
            var label = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 4 };
            label.Children.Add(new TextBlock { Text = titles[i], FontWeight = Microsoft.UI.Text.FontWeights.SemiBold });
            if (node.SortColumnIndex == i)
            {
                label.Children.Add(new FontIcon
                {
                    FontFamily = new FontFamily("Segoe Fluent Icons"),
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
            header.Children.Add(button);
        }
        if (table.Children.Count == 0 || table.Children[0] != header)
        {
            Detach(header);
            table.Children.Insert(0, header);
        }

        foreach (var rowHandle in node.SafeChildren)
        {
            if (!_store.Nodes.TryGetValue(rowHandle, out var row) ||
                !_elements.TryGetValue(rowHandle, out var rowEl) || rowEl is not Grid rowGrid) continue;
            SetEqualColumns(rowGrid, columns);
            rowGrid.Background = row.IsSelected
                ? (Brush)Application.Current.Resources["SubtleFillColorSecondaryBrush"]
                : new SolidColorBrush(Microsoft.UI.Colors.Transparent); // still hit-testable
            for (var i = 0; i < row.SafeChildren.Count; i++)
            {
                if (!_elements.TryGetValue(row.SafeChildren[i], out var cellEl) || cellEl is not FrameworkElement cell) continue;
                Grid.SetColumn(cell, Math.Min(i, columns - 1));
                cell.HorizontalAlignment = IsGreedy(row.SafeChildren[i], horizontal: true)
                    ? HorizontalAlignment.Stretch
                    : HorizontalAlignment.Left; // table cells are leading-aligned
                cell.VerticalAlignment = VerticalAlignment.Center;
            }
        }
    }

    /// <summary>Cells sit at the grid's alignment within their slot (default center), unless greedy.</summary>
    private void AlignLazyGridCells(StrataWinUIWidgetNode node)
    {
        foreach (var h in node.SafeChildren)
        {
            if (!_elements.TryGetValue(h, out var e) || e is not FrameworkElement fe) continue;
            fe.HorizontalAlignment = IsGreedy(h, horizontal: true)
                ? HorizontalAlignment.Stretch
                : node.Kind == "lazyVGrid" ? ToHorizontal(node.HorizontalAlignment) : HorizontalAlignment.Center;
            fe.VerticalAlignment = IsGreedy(h, horizontal: false)
                ? VerticalAlignment.Stretch
                : node.Kind == "lazyHGrid" ? ToVertical(node.VerticalAlignment) : VerticalAlignment.Center;
        }
    }

    private static void SetEqualColumns(Grid grid, int columns)
    {
        if (grid.ColumnDefinitions.Count == columns) return;
        grid.ColumnDefinitions.Clear();
        for (var i = 0; i < columns; i++)
        {
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        }
    }

    private UIElement CreateTableRow(ulong handle)
    {
        // Clicking (or invoking, via UI Automation) a row selects it.
        var row = new StrataTapGestureHost(() => _events.SendClick(handle))
        {
            Padding = new Thickness(8, 6, 8, 6),
            ColumnSpacing = 8,
            CornerRadius = new CornerRadius(4),
        };
        row.Tapped += (_, _) => row.Activate();
        return row;
    }
}
