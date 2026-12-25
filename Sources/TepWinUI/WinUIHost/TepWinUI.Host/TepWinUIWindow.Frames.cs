using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;

namespace TepWinUI.Host;

public sealed partial class TepWinUIWindow
{
    /// <summary>
    /// Moves what the app moves with the frames of the display. Timers of less than two of those are too
    /// coarse on Windows. The app draws all the time while there is a handler, so there is one only while
    /// something moves.
    /// </summary>
    private void FollowFrames(TepWinUINativeBridge bridge)
    {
        void OnRendering(object? sender, object e) => bridge.ShowFrame();
        bridge.FramesWantedChanged += wanted =>
        {
            CompositionTarget.Rendering -= OnRendering;
            if (wanted) CompositionTarget.Rendering += OnRendering;
        };
        Closed += (_, _) => CompositionTarget.Rendering -= OnRendering;
    }
}
