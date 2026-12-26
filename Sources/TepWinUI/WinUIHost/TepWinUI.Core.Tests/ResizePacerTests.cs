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
    public void ALayoutThatChangesOnceDoesNotTellHowLongAStepTakes()
    {
        var pacer = new ResizePacer();
        pacer.Sent(Ms(10));
        pacer.Sent(Ms(200), broughtViews: true);
        pacer.Resized(Ms(1000));
        Assert.Equal(TimeSpan.Zero, pacer.Delay(Ms(1000)));
        pacer.Sent(Ms(200), broughtViews: true); // it does if every step brings other views
        Assert.Equal(ResizePacer.Rest, pacer.Delay(Ms(1000)));
        pacer.Sent(Ms(10));
        Assert.Equal(TimeSpan.Zero, pacer.Delay(Ms(1000)));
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
    public void AViewHasOneFirstSizeAndOneMoreIfASideWasMissing()
    {
        Assert.False(ResizePacer.IsFirstSize(null, 0, 0));
        Assert.True(ResizePacer.IsFirstSize(null, 428, 577));
        Assert.True(ResizePacer.IsFirstSize((0, 0), 428, 577));
        Assert.True(ResizePacer.IsFirstSize(null, 428, 0));
        Assert.False(ResizePacer.IsFirstSize((428, 0), 430, 0));
        Assert.True(ResizePacer.IsFirstSize((428, 0), 430, 577));
        Assert.False(ResizePacer.IsFirstSize((428, 577), 430, 577));
        Assert.False(ResizePacer.IsFirstSize((428, 577), 430, 0));
    }

    [Fact]
    public void ANewLayoutGetsItsFirstSizesInADrag()
    {
        var pacer = new ResizePacer();
        pacer.Sent(Ms(200));
        pacer.Resized(Ms(1000));
        Assert.True(pacer.TakesFirstSizes(Ms(1000)));
        pacer.SentFirstSizes(Ms(1090), Ms(90));
        Assert.True(pacer.TakesFirstSizes(Ms(1090))); // the readers inside the new ones
        Assert.Equal(ResizePacer.Rest, pacer.Delay(Ms(1000))); // the others wait as before
    }

    [Fact]
    public void FirstSizesAllAlongADragTakeAQuarterOfItsTime()
    {
        var pacer = new ResizePacer();
        double now = 0, spent = 0;
        while (now < 10_000)
        {
            if (pacer.TakesFirstSizes(Ms(now)))
            {
                now += 40;
                spent += 40;
                pacer.SentFirstSizes(Ms(now), Ms(40));
            }
            else now += 16;
        }
        Assert.InRange(spent, 2300, 2800);
    }

    [Fact]
    public void ExpensiveFirstSizesGoOnceAndThenWait()
    {
        var pacer = new ResizePacer();
        pacer.SentFirstSizes(Ms(400), Ms(400));
        Assert.False(pacer.TakesFirstSizes(Ms(400)));
        Assert.False(pacer.TakesFirstSizes(Ms(1300)));
        Assert.True(pacer.TakesFirstSizes(Ms(1500)));
    }

    [Fact]
    public void AFirstStepThatIsALittleSlowGetsAnother()
    {
        var pacer = new ResizePacer();
        pacer.Resized(Ms(1000));
        pacer.Sent(Ms(45));
        Assert.Equal(TimeSpan.Zero, pacer.Delay(Ms(1000)));
        pacer.Sent(Ms(24)); // and the drag goes on
        pacer.Sent(Ms(45));
        Assert.Equal(TimeSpan.Zero, pacer.Delay(Ms(1000)));
        pacer.Sent(Ms(45)); // two in a row are no exception
        Assert.Equal(ResizePacer.Rest, pacer.Delay(Ms(1000)));
        pacer.Sent(Ms(45)); // nor is the one at the drag's end
        Assert.Equal(ResizePacer.Rest, pacer.Delay(Ms(1000)));
    }

    [Fact]
    public void AStepThatIsMuchTooSlowGetsNoOther()
    {
        var pacer = new ResizePacer();
        pacer.Resized(Ms(1000));
        pacer.Sent(Ms(61));
        Assert.Equal(ResizePacer.Rest, pacer.Delay(Ms(1000)));
    }

    [Fact]
    public void ASmallUpdateDoesNotTellHowLongAStepTakes()
    {
        var pacer = new ResizePacer();
        pacer.Sent(Ms(1000));
        pacer.Sent(Ms(9), resizedWindow: false); // one text's size
        pacer.Resized(Ms(5000));
        Assert.Equal(ResizePacer.Rest, pacer.Delay(Ms(5000)));
    }

    [Fact]
    public void AnUpdateBetweenStepsThatTakesLongCounts()
    {
        var pacer = new ResizePacer();
        pacer.Sent(Ms(5));
        pacer.Sent(Ms(80), resizedWindow: false);
        pacer.Resized(Ms(1000));
        Assert.Equal(ResizePacer.Rest, pacer.Delay(Ms(1000)));
    }

    [Theory]
    [InlineData(1300, true)] // a page of charts, whose next size took 1,000 ms
    [InlineData(100, false)]
    public void ANewPageIsJudgedByTheTimeItTookToBuild(double cost, bool waits)
    {
        var pacer = new ResizePacer();
        pacer.Sent(Ms(waits ? 5 : 500)); // the page before
        pacer.Sent(Ms(cost), resizedWindow: false, broughtViews: true, newPage: true);
        pacer.Sent(Ms(2), resizedWindow: false);
        pacer.Resized(Ms(5000));
        Assert.Equal(waits ? ResizePacer.Rest : TimeSpan.Zero, pacer.Delay(Ms(5000)));
    }

    [Fact]
    public void AFewNewViewsAreNotANewPage()
    {
        var pacer = new ResizePacer();
        pacer.Sent(Ms(500));
        pacer.Sent(Ms(20), resizedWindow: false, broughtViews: true); // a popover's
        pacer.Sent(Ms(20), resizedWindow: false, broughtViews: true);
        pacer.Resized(Ms(5000));
        Assert.Equal(ResizePacer.Rest, pacer.Delay(Ms(5000)));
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
