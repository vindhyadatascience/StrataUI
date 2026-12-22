using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Media;
using Windows.Foundation;

namespace TepWinUI.Host;

// .clipped(): a panel draws what overflows it unless given a clip, which does not follow its size.
public sealed partial class TepWinUIRenderer
{
    private static void SyncClip(bool isClipped, FrameworkElement element)
    {
        element.SizeChanged -= ClipToSize;
        if (isClipped)
        {
            element.SizeChanged += ClipToSize;
            if (element.ActualWidth > 0) SetClip(element, new Size(element.ActualWidth, element.ActualHeight));
        }
        else if (element.Clip is not null)
        {
            element.Clip = null;
        }
    }

    private static void ClipToSize(object sender, SizeChangedEventArgs e) => SetClip((UIElement)sender, e.NewSize);

    private static void SetClip(UIElement element, Size size) =>
        element.Clip = new RectangleGeometry { Rect = new Rect(0, 0, size.Width, size.Height) };
}
