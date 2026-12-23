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

    private const double StepsInARest = 3;
    private static readonly TimeSpan LongestRest = TimeSpan.FromMilliseconds(600);

    private TimeSpan? _resizedAt;
    private TimeSpan _step;
    private TimeSpan _cost;

    /// <summary>The window has a new size.</summary>
    public void Resized(TimeSpan now)
    {
        // The slowest step of this drag; a new drag starts afresh.
        var step = _resizedAt is { } last ? now - last : TimeSpan.Zero;
        _step = step > LongestRest ? TimeSpan.Zero : step > _step ? step : _step;
        _resizedAt = now;
    }

    /// <summary>The app took this long over the sizes it was sent.</summary>
    public void Sent(TimeSpan cost) => _cost = cost;

    /// <summary>How long to wait before sending; zero to send now.</summary>
    public TimeSpan Delay(TimeSpan now)
    {
        if (_cost <= Quick || _resizedAt is not { } resizedAt) return TimeSpan.Zero;
        var rest = _step * StepsInARest;
        rest = rest < Rest ? Rest : rest > LongestRest ? LongestRest : rest;
        var left = resizedAt + rest - now;
        return left > TimeSpan.Zero ? left : TimeSpan.Zero;
    }
}
