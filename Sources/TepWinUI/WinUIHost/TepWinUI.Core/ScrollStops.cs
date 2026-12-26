namespace TepWinUI.Core;

/// <summary>Where a scroll view with a .scrollTargetBehavior stops, along one axis.</summary>
public static class ScrollStops
{
    /// <summary>The pages of a scroll view, the last of which can overlap the one before.</summary>
    public static IEnumerable<double> Pages(double page, double most)
    {
        if (page <= 0) yield break;
        for (var place = 0.0; place < most + page; place += page) yield return Math.Min(place, most);
    }

    /// <summary>
    /// The nearest place to <paramref name="value"/> that isn't back where the scrolling came from
    /// (<paramref name="settled"/>); with <paramref name="byOne"/>, the next one after that. Null if there is none.
    /// </summary>
    public static double? Nearest(IEnumerable<double> places, double value, double settled, bool byOne = false)
    {
        var moved = value - settled;
        var wanted = byOne && Math.Abs(moved) > 5 ? settled + 6 * Math.Sign(moved) : value;
        double? best = null;
        foreach (var place in places)
        {
            if (moved > 5 && place <= settled + 1 || moved < -5 && place >= settled - 1) continue;
            if (best is not { } known || Math.Abs(place - wanted) < Math.Abs(known - wanted)) best = place;
        }
        return best;
    }
}
