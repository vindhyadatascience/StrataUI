using TepWinUI.Core;
using Xunit;

namespace TepWinUI.Core.Tests;

public class ResizePacerTests
{
    private static TimeSpan Ms(double ms) => TimeSpan.FromMilliseconds(ms);

    [Fact]
    public void AQuickAppGetsEverySize()
    {
        var pacer = new ResizePacer();
        pacer.Resized(Ms(1000));
        Assert.Equal(TimeSpan.Zero, pacer.Delay(Ms(1000)));
        pacer.Sent(Ms(10));
        pacer.Resized(Ms(1016));
        Assert.Equal(TimeSpan.Zero, pacer.Delay(Ms(1016)));
    }

    [Fact]
    public void ASlowAppWaitsForTheDragToRest()
    {
        var pacer = new ResizePacer();
        pacer.Sent(Ms(200));
        pacer.Resized(Ms(1000));
        Assert.Equal(ResizePacer.Rest, pacer.Delay(Ms(1000)));
        pacer.Resized(Ms(1030)); // still dragging: the wait starts again
        Assert.Equal(Ms(100), pacer.Delay(Ms(1050)));
        Assert.Equal(TimeSpan.Zero, pacer.Delay(Ms(1150)));
    }

    [Fact]
    public void SizesThatNoResizeCausedAreNotHeldBack()
    {
        var pacer = new ResizePacer();
        pacer.Sent(Ms(500));
        Assert.Equal(TimeSpan.Zero, pacer.Delay(Ms(1000)));
        pacer.Resized(Ms(1000));
        Assert.Equal(TimeSpan.Zero, pacer.Delay(Ms(5000)));
    }

    [Fact]
    public void StepsThatAreFarApartAreStillOneDrag()
    {
        var pacer = new ResizePacer();
        pacer.Sent(Ms(200));
        pacer.Resized(Ms(1000));
        pacer.Resized(Ms(1110));
        pacer.Resized(Ms(1130));
        Assert.Equal(Ms(130), pacer.Delay(Ms(1330))); // three times the slowest step, 110 ms
        pacer.Resized(Ms(1700));
        Assert.Equal(Ms(600), pacer.Delay(Ms(1700))); // but never very long
        pacer.Resized(Ms(9000)); // another drag
        Assert.Equal(ResizePacer.Rest, pacer.Delay(Ms(9000)));
    }

    [Fact]
    public void AnAppThatBecameQuickGetsThemAgain()
    {
        var pacer = new ResizePacer();
        pacer.Sent(Ms(200));
        pacer.Sent(Ms(5));
        pacer.Resized(Ms(1000));
        Assert.Equal(TimeSpan.Zero, pacer.Delay(Ms(1000)));
    }
}
