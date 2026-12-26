using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Media.Imaging;
using TepWinUI.Core;
using Windows.Graphics.Imaging;

namespace TepWinUI.Host;

/// <summary>The app's own picture of what is dragged: a session of its own, drawn once.</summary>
public partial class TepWinUIRenderer
{
    private static async Task ShowDragPreviewAsync(FrameworkElement source, ulong session, DragStartingEventArgs args)
    {
        var deferral = args.GetDeferral();
        try
        {
            if (await DrawSessionAsync(source, session) is not { } picture) return; // the view itself then
            var points = 96 / picture.DpiX;
            args.DragUI.SetContentFromSoftwareBitmap(picture, new(picture.PixelWidth * points / 2, picture.PixelHeight * points / 2));
        }
        catch (Exception e)
        {
            // Without its picture the drag still goes on.
            System.Diagnostics.Trace.WriteLine($"TepUI: no drag preview: {e.Message}");
        }
        finally
        {
            deferral.Complete();
        }
    }

    /// <summary>Draws a session in the window of <paramref name="source"/>, out of sight, and ends it. Null if it has no size.</summary>
    internal static async Task<SoftwareBitmap?> DrawSessionAsync(FrameworkElement source, ulong session)
    {
        var store = new TepWinUIStore();
        var bridge = new TepWinUINativeBridge(session, store);
        var probes = new Grid { Visibility = Visibility.Collapsed };
        // A margin of the root view is part of the picture, so it is this box that is drawn, with a background: a picture ends where nothing is drawn.
        var box = new Grid { RequestedTheme = source.ActualTheme, Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent) };
        var away = new Canvas { IsHitTestVisible = false, Children = { box } };
        Canvas.SetLeft(box, -100_000);
        var window = source.XamlRoot.Content as Panel;
        TepWinUIRenderer? renderer = null;
        try
        {
            if (window is null) return null;
            window.Children.Add(away);
            renderer = new TepWinUIRenderer(store, bridge);
            renderer.AttachThemeProbeHost(probes);
            bridge.SyncInitialTree();
            if (renderer.CurrentRootElement is not { } root) return null;
            box.Children.Add(root);
            box.Children.Add(probes);
            // A view that reads its size is complete some frames later.
            box.UpdateLayout();
            for (var i = 0; i < 10 && renderer.HasUnsizedViews; i++) await Task.Delay(16);
            if (box.ActualWidth <= 0 || box.ActualHeight <= 0) return null;
            var bitmap = new RenderTargetBitmap();
            await bitmap.RenderAsync(box);
            if (bitmap.PixelWidth == 0) return null;
            var picture = SoftwareBitmap.CreateCopyFromBuffer(
                await bitmap.GetPixelsAsync(), BitmapPixelFormat.Bgra8, bitmap.PixelWidth, bitmap.PixelHeight, BitmapAlphaMode.Premultiplied);
            picture.DpiX = picture.DpiY = 96 * source.XamlRoot.RasterizationScale;
            return picture;
        }
        finally
        {
            window?.Children.Remove(away);
            renderer?.CloseNativeViews();
            bridge.Dispose();
        }
    }

    /// <summary>For tests: what a drag of this view would show, or null for the view itself.</summary>
    internal async Task<SoftwareBitmap?> DragPreviewOfAsync(ulong handle)
    {
        if (_store.Nodes.GetValueOrDefault(handle)?.DragPayload is not { } payload || !_elements.TryGetValue(handle, out var element)) return null;
        if (_events.BeginDrag(payload, 0, 0) is null) return null;
        try
        {
            return _events.DragPreviewSession() is var session and not 0 ? await DrawSessionAsync((FrameworkElement)element, session) : null;
        }
        finally
        {
            _events.EndDrag(false);
        }
    }
}
