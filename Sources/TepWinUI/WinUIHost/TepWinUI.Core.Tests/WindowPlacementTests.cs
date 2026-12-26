using TepWinUI.Core;
using Xunit;

namespace TepWinUI.Core.Tests;

public class WindowPlacementTests
{
    private static readonly (int, int, int, int) Work = (0, 0, 1920, 1140);

    [Fact]
    public void ANewWindowStepsAside()
    {
        Assert.Equal((100, 80), WindowPlacement.StepAside((100, 80, 900, 700), [(400, 80)], 60, Work));
        Assert.Equal((160, 140), WindowPlacement.StepAside((100, 80, 900, 700), [(103, 78)], 60, Work));
        Assert.Equal((220, 200), WindowPlacement.StepAside((100, 80, 900, 700), [(100, 80), (160, 140)], 60, Work));
    }

    [Fact]
    public void ANewWindowWithoutRoomStepsToTheEdge()
    {
        // The first is as far right as it goes, and nearly as high as the display.
        Assert.Equal((0, 0), WindowPlacement.StepAside((128, 7, 1792, 1121), [(128, 7)], 60, Work));
        Assert.Equal((60, 0), WindowPlacement.StepAside((128, 7, 1792, 1121), [(128, 7), (0, 0)], 60, Work));
    }

    [Fact]
    public void AWindowThatFillsTheDisplayStays() =>
        Assert.Equal((0, 0), WindowPlacement.StepAside((0, 0, 1920, 1140), [(0, 0)], 60, Work));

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
