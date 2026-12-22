using TepWinUI.Core;
using Xunit;

namespace TepWinUI.Core.Tests;

public class WindowPlacementTests
{
    private static readonly (int, int, int, int) Work = (0, 0, 1920, 1140);

    [Fact]
    public void AFrameOnTheDisplayStays() =>
        Assert.Equal((100, 80, 900, 700), WindowPlacement.Fit((100, 80, 900, 700), Work));

    [Fact]
    public void AFrameOverTheEdgeMovesBack() =>
        Assert.Equal((150, 30, 1770, 1110), WindowPlacement.Fit((182, 182, 1770, 1110), Work));

    [Fact]
    public void AFrameLargerThanTheDisplayShrinks() =>
        Assert.Equal((0, 0, 1920, 1140), WindowPlacement.Fit((50, 50, 2600, 1500), Work));

    [Fact]
    public void ADisplayToTheLeftHasNegativeCoordinates() =>
        Assert.Equal((-1920, 0, 1000, 800), WindowPlacement.Fit((-2000, -20, 1000, 800), (-1920, 0, 1920, 1040)));
}
