using TepWinUI.Core;
using Xunit;

namespace TepWinUI.Core.Tests;

public sealed class SelectorOverflowTests
{
    private static readonly double[] Widths = { 80, 70, 60, 90, 100 };   // 400 in all

    [Theory]
    [InlineData(400, 0, new[] { 0, 1, 2, 3, 4 })]
    [InlineData(399.6, 0, new[] { 0, 1, 2, 3, 4 })]    // rounding
    [InlineData(399, 0, new[] { 0, 1, 2, 3 })]
    [InlineData(300, 0, new[] { 0, 1, 2 })]
    [InlineData(300, 4, new[] { 0, 4 })]               // the selected one takes the room of 1 and 2
    [InlineData(300, 2, new[] { 0, 1, 2 })]
    [InlineData(300, -1, new[] { 0, 1, 2 })]
    [InlineData(60, 3, new[] { 3 })]                   // never empty, and never without the selection
    [InlineData(60, -1, new[] { 0 })]
    public void ShowsWhatFitsAndAlwaysTheSelection(double available, int selected, int[] expected)
        => Assert.Equal(expected, SelectorOverflow.Shown(Widths, available, 70, selected));

    [Fact]
    public void OneOptionNeedsNoMenu() => Assert.Equal(new[] { 0 }, SelectorOverflow.Shown(new[] { 500.0 }, 100, 70, 0));

    [Fact]
    public void NoOptionsShowNothing() => Assert.Empty(SelectorOverflow.Shown(Array.Empty<double>(), 100, 70, -1));
}
