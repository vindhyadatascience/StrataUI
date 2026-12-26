using TepWinUI.Core;
using Xunit;

namespace TepWinUI.Core.Tests;

public class ScrollStopsTests
{
    private static readonly double[] Rows = Enumerable.Range(0, 37).Select(i => i * 50.0).ToArray();

    [Theory]
    [InlineData(12, 0, 50)] // a little is enough to go on
    [InlineData(240, 50, 250)]
    [InlineData(238, 250, 200)] // and to go back
    [InlineData(3, 0, 0)] // this is no scrolling
    public void StopsAtTheNearestViewInTheDirectionItMoved(double value, double settled, double stop) =>
        Assert.Equal(stop, ScrollStops.Nearest(Rows, value, settled));

    [Theory]
    [InlineData(240, 50, 100)]
    [InlineData(20, 100, 50)]
    [InlineData(100, 100, 100)]
    public void GoesOneViewOnAtMost(double value, double settled, double stop) =>
        Assert.Equal(stop, ScrollStops.Nearest(Rows, value, settled, byOne: true));

    [Fact]
    public void TheLastPageCanBeShort()
    {
        Assert.Equal([0, 220, 440, 500], ScrollStops.Pages(220, 500));
        Assert.Equal([0], ScrollStops.Pages(220, 0));
        Assert.Empty(ScrollStops.Pages(0, 500));
    }

    [Fact]
    public void WithoutAPlaceToGoItStays() => Assert.Null(ScrollStops.Nearest([], 40, 0));
}
