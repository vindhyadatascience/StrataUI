using TepWinUI.Core;
using Xunit;

namespace TepWinUI.Core.Tests;

public class ListRowRangeTests
{
    // List 1 shows row 10, then a section (2) with rows 11 and 12, then row 13. They were numbered in another order.
    private static readonly Dictionary<ulong, ulong[]> Children = new() { [1] = [10, 2, 13], [2] = [11, 12], [11] = [20] };
    private static readonly Dictionary<ulong, int> Numbers = new() { [10] = 5, [11] = 0, [12] = 9, [13] = 3, [20] = 7 };

    private static List<int> Between(int anchor, int clicked) => ListRowRange.Between(
        1, anchor, clicked, v => Children.GetValueOrDefault(v, []), v => Numbers.TryGetValue(v, out var n) ? n : null);

    [Fact]
    public void ARangeFollowsTheOrderOnScreen() => Assert.Equal([5, 0, 9, 3], Between(5, 3));

    [Fact]
    public void ARangeUpwardsHasTheSameRows() => Assert.Equal([0, 9, 3], Between(3, 0));

    [Fact]
    public void ARowAloneIsARange() => Assert.Equal([9], Between(9, 9));

    [Fact]
    public void WithoutItsStartOnlyTheRowClickedIsLeft() => Assert.Equal([9], Between(4, 9));

    [Fact]
    public void WhatIsInARowIsNoRow() => Assert.DoesNotContain(7, Between(5, 3));
}
