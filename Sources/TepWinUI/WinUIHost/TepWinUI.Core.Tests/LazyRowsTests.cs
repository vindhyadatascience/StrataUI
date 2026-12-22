using TepWinUI.Core;
using Xunit;

namespace TepWinUI.Core.Tests;

public sealed class LazyRowsTests
{
    private static TepLazyRows Rows(int first, int count, int total = 1000) => new(1, 0, first, first, count, count, total);

    // Rows 50 high in a panel whose header takes 20.
    private static LazyRowsGeometry Geometry(TepLazyRows rows) =>
        new(20, 20 + rows.BuiltFirst * 50, 20 + rows.BuiltEnd * 50, new LazyRowHeights(rows.Total, 300, 50));

    private static (int, int)? Needed(TepLazyRows rows, double top, double height = 500) =>
        Geometry(rows).Needed(top, top + height, rows);

    [Fact]
    public void NothingIsNeededWhileTheBuiltRowsReachBeyondTheViewport()
    {
        Assert.Null(Needed(Rows(0, 40), 0));
        Assert.Null(Needed(Rows(0, 40), 1000));
    }

    [Fact]
    public void RowsAreNeededBeforeTheBuiltOnesRunOut()
    {
        // Rows 29.6 to 39.6 show, so 11 of the 40 are in view with none beyond.
        Assert.Equal((13, 56), Needed(Rows(0, 40), 1500));
        Assert.Equal((83, 126), Needed(Rows(100, 40), 5000));
    }

    [Fact]
    public void AJumpBuildsTheRowsWhereItLands() => Assert.Equal((483, 526), Needed(Rows(0, 40), 25000));

    [Fact]
    public void TheEndsAreClamped()
    {
        Assert.Equal((0, 25), Needed(Rows(500, 40), 0));
        Assert.Equal((975, 1000), Needed(Rows(0, 40), 20 + 1000 * 50 - 500));
        Assert.Null(Needed(Rows(975, 25), 20 + 1000 * 50 - 500));
        Assert.Equal((989, 1000), Needed(Rows(0, 40), 90000)); // past the end
    }

    [Fact]
    public void FarTooManyBuiltRowsAreLetGo()
    {
        Assert.Equal((0, 25), Needed(Rows(0, 200), 0));
        Assert.Null(Needed(Rows(0, 25), 0));
        Assert.Null(Needed(Rows(0, 80), 0));
    }

    [Fact]
    public void WhatIsAskedForIsEnough()
    {
        for (var top = 0.0; top < 50000; top += 777)
        {
            if (Needed(Rows(0, 1), top) is not var (first, end)) continue;
            Assert.Null(Needed(Rows(first, end - first), top));
        }
    }

    [Fact]
    public void BuiltRowsOfAnotherHeightAreFoundByTheirOwn()
    {
        var rows = Rows(100, 40);
        var geometry = new LazyRowsGeometry(0, 5000, 5000 + 40 * 100, new LazyRowHeights(1000, 300, 50));
        Assert.Equal(120, geometry.RowAt(7000, rows));
        Assert.Equal(142, geometry.RowAt(9100, rows));
        Assert.Equal(10, geometry.RowAt(500, rows));
    }

    [Fact]
    public void KnownHeightsAreUsedAndTheRestEstimated()
    {
        var heights = new LazyRowHeights(10, 300, 50) { [2] = 80, [3] = 20 };
        Assert.Equal(200, heights.Sum(0, 4));
        Assert.Equal(100, heights.Sum(2, 2));
        Assert.Equal(100, heights.Sum(8, 5));
        Assert.Equal(2.5, heights.RowAt(140, 0));
        Assert.Equal(4.5, heights.RowAt(125, 2));
        Assert.Equal(0, heights.RowAt(-9, 0));
        Assert.Equal(10, heights.RowAt(9999, 0));
    }

    [Fact]
    public void EstimatesTakeUpWhatRowsAboveTurnOutToDiffer()
    {
        var heights = new LazyRowHeights(10, 300, 50) { [2] = 80 };
        Assert.Equal(0, heights.FitLeading(5, 280));       // the four not built share 200
        Assert.Equal(280, heights.Sum(0, 5));
        Assert.Equal(50, heights.Sum(5, 1));               // rows further down keep theirs
        Assert.Equal(-6, heights.FitLeading(5, 90));       // at least 4 each
        for (var i = 0; i < 5; i++) heights[i] = 30;
        Assert.Equal(25, heights.FitLeading(5, 175));      // all known: nothing gives
    }

    [Fact]
    public void AnEmptyViewportNeedsNothing() => Assert.Null(Needed(Rows(0, 40), 30000, 0));
}
