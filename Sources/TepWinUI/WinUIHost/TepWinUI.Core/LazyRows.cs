using System.Text.Json;

namespace TepWinUI.Core;

/// <summary>
/// The rows of a long list that a placeholder stands in for, and the ones around it that are
/// built (<c>LazyRowsSpan</c> in Swift).
/// </summary>
public sealed record TepLazyRows(ulong Group, int First, int Count, int BuiltFirst, int BuiltCount, int BuiltWidgets, int Total)
{
    /// <summary>Whether the placeholder comes before the built rows.</summary>
    public bool IsLeading => First < BuiltFirst;
    public int BuiltEnd => BuiltFirst + BuiltCount;

    internal static TepLazyRows? Parse(JsonElement node)
    {
        if (!node.TryGetProperty("lazyRows", out var v) || v.ValueKind != JsonValueKind.Array || v.GetArrayLength() != 7) return null;
        return new TepLazyRows(v[0].GetUInt64(), v[1].GetInt32(), v[2].GetInt32(), v[3].GetInt32(), v[4].GetInt32(), v[5].GetInt32(), v[6].GetInt32());
    }
}

/// <summary>
/// The heights, spacing included, a lazily built list's rows had when they were last built, and
/// estimates for the others: a placeholder is as tall as the rows it replaces.
/// </summary>
/// <param name="total">How many rows there are.</param>
/// <param name="width">The width the rows were laid out at.</param>
/// <param name="estimate">The height of a row that has not been built.</param>
public sealed class LazyRowHeights(int total, double width, double estimate)
{
    private const double MinEstimate = 4;

    private readonly double[] _known = new double[total]; // 0: not built yet
    private readonly double[] _estimates = Enumerable.Repeat(Math.Max(estimate, MinEstimate), total).ToArray();

    public int Total => _known.Length;
    public double Width => width;

    /// <summary>A row's height. Setting it records what it was when built.</summary>
    public double this[int row]
    {
        get => _known[row] > 0 ? _known[row] : _estimates[row];
        set => _known[row] = value;
    }

    public double Sum(int first, int count)
    {
        var sum = 0.0;
        for (var i = first; i < Math.Min(first + count, Total); i++) sum += this[i];
        return sum;
    }

    /// <summary>
    /// Changes the estimates of the first <paramref name="count"/> rows so that they add up to
    /// <paramref name="height"/>; returns how much of it they cannot take up.
    /// </summary>
    public double FitLeading(int count, double height)
    {
        var known = 0.0;
        var unknown = 0;
        for (var i = 0; i < count; i++)
        {
            if (_known[i] > 0) known += _known[i];
            else unknown++;
        }
        if (unknown == 0) return height - known;
        var each = Math.Max(MinEstimate, (height - known) / unknown);
        for (var i = 0; i < count; i++) _estimates[i] = each;
        return height - known - each * unknown;
    }

    /// <summary>The row <paramref name="distance"/> below the top of row <paramref name="from"/>, with a fraction for how far into it.</summary>
    public double RowAt(double distance, int from)
    {
        for (var row = from; row < Total; row++)
        {
            if (distance < this[row]) return row + Math.Max(0, distance) / this[row];
            distance -= this[row];
        }
        return Total;
    }
}

/// <summary>Where a lazily built list's rows are, top to bottom, in its panel's coordinates.</summary>
/// <param name="HiddenTop">Where the rows before the built ones start.</param>
/// <param name="BuiltTop">Where the built rows start.</param>
/// <param name="BuiltBottom">Where the rows after them start.</param>
/// <param name="Heights">The heights of the hidden rows.</param>
public sealed record LazyRowsGeometry(double HiddenTop, double BuiltTop, double BuiltBottom, LazyRowHeights Heights)
{
    /// <summary>The row at <paramref name="y"/>, with a fraction for how far into it.</summary>
    public double RowAt(double y, TepLazyRows rows)
    {
        if (y < BuiltTop) return Heights.RowAt(y - HiddenTop, 0);
        if (y >= BuiltBottom || BuiltBottom <= BuiltTop) return Heights.RowAt(y - BuiltBottom, rows.BuiltEnd);
        return rows.BuiltFirst + (y - BuiltTop) / (BuiltBottom - BuiltTop) * rows.BuiltCount;
    }

    /// <summary>
    /// The rows to build for a viewport, or null while the built ones reach half a page beyond it
    /// either way. A page and a half is built each way, so a list asks again only after scrolling
    /// about a page. Rows built for an estimate that was far too low, as after a long jump, go again.
    /// </summary>
    public (int First, int End)? Needed(double viewportTop, double viewportBottom, TepLazyRows rows)
    {
        if (viewportBottom <= viewportTop) return null;
        var first = Math.Min((int)Math.Floor(RowAt(viewportTop, rows)), rows.Total - 1);
        var end = Math.Clamp((int)Math.Ceiling(RowAt(viewportBottom, rows)), first + 1, rows.Total);
        var page = end - first;
        var margin = Math.Max(page * 3 / 2, 10);
        var isEnough = rows.BuiltFirst <= Math.Max(0, first - page / 2) && rows.BuiltEnd >= Math.Min(rows.Total, end + page / 2);
        if (isEnough && rows.BuiltCount <= 2 * (page + 2 * margin)) return null;
        return (Math.Max(0, first - margin), Math.Min(rows.Total, end + margin));
    }
}
