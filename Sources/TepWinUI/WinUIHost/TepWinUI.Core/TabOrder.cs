using System.Text.Json;

namespace TepWinUI.Core;

/// <summary>The tabs of <c>.windowTabs</c>, as Swift sends them.</summary>
public sealed record TepWinUIWindowTabs(IReadOnlyList<TepWinUIWindowTab> Tabs, string? Selected, bool CanAdd, bool CanMove)
{
    internal static TepWinUIWindowTabs? From(JsonElement widget)
    {
        if (!widget.TryGetProperty("windowTabs", out var strip) || strip.ValueKind != JsonValueKind.Object) return null;
        var tabs = strip.GetProperty("tabs").EnumerateArray().Select(tab => new TepWinUIWindowTab(
            tab.GetProperty("key").GetString() ?? "", tab.GetProperty("title").GetString() ?? "", tab.GetProperty("isClosable").GetBoolean()));
        return new(tabs.ToList(), strip.TryGetProperty("selected", out var selected) ? selected.GetString() : null,
            strip.GetProperty("canAdd").GetBoolean(), strip.GetProperty("canMove").GetBoolean());
    }
}

public sealed record TepWinUIWindowTab(string Key, string Title, bool IsClosable);

public static class TabOrder
{
    /// <summary>
    /// The one tab that a drag moved, and its place now; null when the order is the same. Of two
    /// neighbors that changed places either may have moved, with the same result.
    /// </summary>
    public static (string Key, int Index)? Moved(IReadOnlyList<string> before, IReadOnlyList<string> now)
    {
        if (before.Count != now.Count || before.SequenceEqual(now)) return null;
        for (var index = 0; index < now.Count; index++)
        {
            var moved = before.Where(k => k != now[index]).ToList();
            if (moved.Count != before.Count - 1) return null;
            moved.Insert(index, now[index]);
            if (moved.SequenceEqual(now) && before[index] != now[index]) return (now[index], index);
        }
        return null;
    }
}
