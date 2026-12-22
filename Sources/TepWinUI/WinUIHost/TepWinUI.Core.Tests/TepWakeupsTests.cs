using TepWinUI.Core;
using Xunit;

namespace TepWinUI.Core.Tests;

public sealed class TepWakeupsTests
{
    [Fact]
    public void EveryWindowIsWokenAndClosingOneLeavesTheOthers()
    {
        Action? callback = null;
        var woken = new List<string>();
        Action first = () => woken.Add("first"), second = () => woken.Add("second");
        var wakeups = new TepWakeups(wakeAll => callback = wakeAll);

        wakeups.Add(first);
        wakeups.Add(second);
        callback!();
        Assert.Equal(new[] { "first", "second" }, woken);

        woken.Clear();
        wakeups.Remove(second);
        Assert.Equal(new[] { "first" }, woken); // for work the closed window had been woken for
        callback!();
        Assert.Equal(new[] { "first", "first" }, woken);

        wakeups.Remove(first);
        Assert.Null(callback);
    }
}
