using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;

namespace TepWinUI.Host;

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
public sealed partial class TepWinUIRenderer
{
    private readonly Dictionary<ulong, string> _gridSignatures = new();

    private void SyncGridsAndTables()
    {
        foreach (var node in _store.Nodes.Values)
        {
            switch (node.Kind)
            {
                case "grid" when TryGetContentElement(node.Handle, out var el) && el is Grid grid:
                    LayoutSwiftUIGrid(node, grid);
                    break;
                case "table" when _tables.TryGetValue(node.Handle, out var table):
                    LayoutTable(node, table);
                    break;
                case "lazyVGrid" or "lazyHGrid":
                    AlignLazyGridCells(node);
                    break;
            }
        }
    }

    private void LayoutSwiftUIGrid(TepWinUIWidgetNode node, Grid grid)
    {
        // Rows of cell handles; a single-element row with spans == true is a full-width view.
        var rows = new List<(IReadOnlyList<ulong> cells, bool spans, TepWinUIWidgetNode? row)>();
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
            TryGetContentElement(h, out var e) && e is FrameworkElement { Parent: var p } && p == grid);
        if (!placed || !_gridSignatures.TryGetValue(node.Handle, out var last) || last != signature)
        {
            grid.Children.Clear();
            // A GridRow's own panel is never shown, but it still owns the cells it was given; WinUI
            // reports Parent == null for children of a panel outside the tree, so empty it here.
            foreach (var (_, _, row) in rows)
            {
                if (row is not null && TryGetContentElement(row.Handle, out var rowEl) && rowEl is Panel rowPanel)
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

    /// <summary>Cells sit at the grid's alignment within their slot (default center), unless greedy.</summary>
    private void AlignLazyGridCells(TepWinUIWidgetNode node)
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

}
