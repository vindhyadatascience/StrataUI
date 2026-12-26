namespace TepWinUI.Core;

/// <summary>
/// Decides when the app hears of new sizes while its window is being resized. An app that takes
/// them quickly gets them all along a drag. One that takes long would hold the window up at
/// every step, so it gets them when the drag rests; until then XAML stretches what is there.
/// </summary>
public sealed class ResizePacer
{
    /// <summary>
    /// A drag rests when the window has kept its size this long, or longer in a window whose own
    /// layout takes so long that the steps of a drag are far apart.
    /// </summary>
    public static readonly TimeSpan Rest = TimeSpan.FromMilliseconds(120);

    /// <summary>The longest an app can take and still get sizes during a drag.</summary>
    public static readonly TimeSpan Quick = TimeSpan.FromMilliseconds(30);

    /// <summary>
    /// What the first sizes of new views may cost at once. A new layout sends them two or three
    /// times, as readers inside one another each wait for the outer one.
    /// </summary>
    public static readonly TimeSpan FirstSizes = TimeSpan.FromMilliseconds(150);

    /// <summary>The share of the time they may take beyond that, as when a list grows and gets rows.</summary>
    private const double FirstSizesShare = 0.25;

    /// <summary>
    /// The longest that sizes the app may have wait for a moment in which the window has nothing to do.
    /// The steps of a drag can leave none for seconds. Waiting less costs the window more of its steps.
    /// </summary>
    public static readonly TimeSpan LongestWait = TimeSpan.FromMilliseconds(200);

    private const double StepsInARest = 3;
    private static readonly TimeSpan LongestRest = TimeSpan.FromMilliseconds(600);

    private TimeSpan? _resizedAt;
    private TimeSpan _step;
    private TimeSpan _cost;
    private bool _broughtViews;
    private TimeSpan _firstCost;
    private TimeSpan _firstAt;

    /// <summary>The window has a new size.</summary>
    public void Resized(TimeSpan now)
    {
        // The slowest step of this drag; a new drag starts afresh.
        var step = _resizedAt is { } last ? now - last : TimeSpan.Zero;
        _step = step > LongestRest ? TimeSpan.Zero : step > _step ? step : _step;
        _resizedAt = now;
    }

    /// <summary>
    /// What a new size takes of the time in which the app first built a page: a guess for the first
    /// step of a drag, until one has been measured.
    /// </summary>
    private const double ShareOfANewPage = 0.25;

    /// <summary>
    /// The app took this long over the sizes it was sent. With the window's own size among them it tells
    /// how long the next step takes. Without, it can be one small view's, and only tells if it took longer.
    /// </summary>
    /// <param name="broughtViews">Whether other views came of it, as when a layout changes at some width. That
    /// says little about the next step, unless each one does it.</param>
    /// <param name="newPage">Whether most views are new: what was measured before was another page's.</param>
    public void Sent(TimeSpan cost, bool resizedWindow = true, bool broughtViews = false, bool newPage = false)
    {
        if (newPage && !resizedWindow) _cost = cost * ShareOfANewPage;
        else if (!broughtViews || resizedWindow && _broughtViews) _cost = resizedWindow || cost > _cost ? cost : _cost;
        if (resizedWindow) _broughtViews = broughtViews;
    }

    /// <summary>
    /// Whether the app has yet to hear of a view's size. One with a single side is worth sending,
    /// as an empty row can be there to measure a width, but the whole size still is news after it.
    /// </summary>
    public static bool IsFirstSize((double Width, double Height)? sent, double width, double height)
    {
        var sides = (width > 0 ? 1 : 0) + (height > 0 ? 1 : 0);
        var known = sent is { } size ? (size.Width > 0 ? 1 : 0) + (size.Height > 0 ? 1 : 0) : 0;
        return known == 0 ? sides > 0 : known == 1 && sides == 2;
    }

    /// <summary>
    /// Whether the first sizes of new views may go while the others wait. Their content was built
    /// for the window's size and may be cut off or empty, where other views only are a little off.
    /// </summary>
    public bool TakesFirstSizes(TimeSpan now) => FirstCost(now) < FirstSizes;

    /// <summary>The app took this long over first sizes. It says nothing about a whole new size.</summary>
    public void SentFirstSizes(TimeSpan now, TimeSpan cost)
    {
        _firstCost = FirstCost(now) + cost;
        _firstAt = now;
    }

    private TimeSpan FirstCost(TimeSpan now)
    {
        var left = _firstCost - (now - _firstAt) * FirstSizesShare;
        return left > TimeSpan.Zero ? left : TimeSpan.Zero;
    }

    /// <summary>How long to wait before sending; zero to send now.</summary>
    public TimeSpan Delay(TimeSpan now)
    {
        if (_cost <= Quick || _resizedAt is not { } resizedAt) return TimeSpan.Zero;
        var rest = _step * StepsInARest;
        rest = rest < Rest ? Rest : rest > LongestRest ? LongestRest : rest;
        var left = resizedAt + rest - now;
        return left > TimeSpan.Zero ? left : TimeSpan.Zero;
    }

    /// <summary>
    /// Whether sizes have waited too long for their turn. Those that wait for the drag to rest never have.
    /// </summary>
    /// <param name="queuedAt">When the first of them was queued: newer ones don't put it off.</param>
    public bool IsOverdue(TimeSpan queuedAt, TimeSpan now) => Delay(now) == TimeSpan.Zero && now - queuedAt >= LongestWait;
}
