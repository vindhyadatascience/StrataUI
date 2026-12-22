namespace TepWinUI.Core;

/// <summary>Which options of a segmented picker its row shows; the rest go in a "More" menu.</summary>
public static class SelectorOverflow
{
    /// <summary>
    /// The indices shown, in order. All of them when they fit; otherwise as many from the start
    /// as fit beside the menu's button. The selected one is always shown, in the last place when
    /// it would not have fitted, and at least one option is.
    /// </summary>
    public static IReadOnlyList<int> Shown(IReadOnlyList<double> widths, double available, double moreWidth, int selected)
    {
        var all = Enumerable.Range(0, widths.Count).ToList();
        // Half a pixel: layout rounding must not send the last option to the menu.
        if (widths.Count <= 1 || widths.Sum() <= available + 0.5) return all;

        var room = available - moreWidth + 0.5;
        var shown = new List<int>();
        var used = 0.0;
        foreach (var index in all)
        {
            if (used + widths[index] > room) break;
            shown.Add(index);
            used += widths[index];
        }
        if (selected >= 0 && selected < widths.Count && !shown.Contains(selected))
        {
            while (shown.Count > 0 && used + widths[selected] > room)
            {
                used -= widths[shown[^1]];
                shown.RemoveAt(shown.Count - 1);
            }
            shown.Add(selected);
        }
        if (shown.Count == 0) shown.Add(0);
        return shown;
    }
}
