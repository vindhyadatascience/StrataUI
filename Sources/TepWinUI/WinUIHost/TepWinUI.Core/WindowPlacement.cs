namespace TepWinUI.Core;

/// <summary>Where a window goes so that all of it is on its display.</summary>
public static class WindowPlacement
{
    /// <summary>
    /// The frame moved, and shrunk if it must be, to lie inside the work area (the display
    /// without the taskbar). A frame that already does is returned as it is. All in pixels.
    /// </summary>
    public static (int X, int Y, int Width, int Height) Fit(
        (int X, int Y, int Width, int Height) frame, (int X, int Y, int Width, int Height) workArea)
    {
        var width = Math.Min(frame.Width, workArea.Width);
        var height = Math.Min(frame.Height, workArea.Height);
        return (Math.Clamp(frame.X, workArea.X, workArea.X + workArea.Width - width),
                Math.Clamp(frame.Y, workArea.Y, workArea.Y + workArea.Height - height), width, height);
    }
}
