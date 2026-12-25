using System.Numerics;
using Microsoft.UI;
using Microsoft.UI.Composition;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Hosting;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    private static bool WantsShadow(TepWinUIWidgetNode node) => node.ShadowRadius is not null;

    /// <summary>A view needing the overlay host: a shadow under it, or a badge on it (not a tab's content).</summary>
    private bool WantsOverlay(TepWinUIWidgetNode node) =>
        WantsShadow(node) || (node.BadgeText is not null && !IsTabContent(_store.Nodes.Values.FirstOrDefault(n => n.SafeChildren.Contains(node.Handle))));

    /// <summary>
    /// .shadow(color:radius:x:y:) (strata-637.5): a composition DropShadow on a layer behind the
    /// view. The view's decoration wrapper goes into a Grid with that layer under it; the shadow
    /// takes the shape of what the view draws: its background (with corners) if it has one,
    /// else the text, image or shape's own alpha.
    /// </summary>
    private void SyncShadow(TepWinUIWidgetNode node, Decoration decoration, bool attached)
    {
        if (decoration.ShadowHost is null)
        {
            if (!WantsOverlay(node)) return;
            var host = new Grid();
            var layer = new Canvas { IsHitTestVisible = false };
            host.Children.Add(layer);
            decoration.ShadowHost = host;
            decoration.ShadowLayer = layer;
            var wrapper = decoration.Wrapper;
            Rewrap(node.Handle, wrapper, host, attached);
            wrapper.HorizontalAlignment = HorizontalAlignment.Stretch;
            wrapper.VerticalAlignment = VerticalAlignment.Stretch;
            host.Children.Add(wrapper);
            var handle = node.Handle;
            void Refresh(object s, SizeChangedEventArgs e)
            {
                if (_store.Nodes.TryGetValue(handle, out var n) && _decorations.TryGetValue(handle, out var d)) UpdateShadow(n, d);
            }
            wrapper.SizeChanged += Refresh;
            host.SizeChanged += Refresh; // a view of a set size moves, not resizes, in a new host size
            if (decoration.Content is FrameworkElement fe) fe.SizeChanged += Refresh;
        }
        if (node.FillMaxWidth) decoration.ShadowHost.HorizontalAlignment = HorizontalAlignment.Stretch;
        if (node.FillMaxHeight) decoration.ShadowHost.VerticalAlignment = VerticalAlignment.Stretch;
        UpdateShadow(node, decoration);
        SyncOverlayBadge(node, decoration.ShadowHost);
    }

    /// <summary>.badge on a view (e.g. a List row): an InfoBadge at its trailing edge.</summary>
    private void SyncOverlayBadge(TepWinUIWidgetNode node, Grid host)
    {
        var existing = host.Children.OfType<InfoBadge>().FirstOrDefault();
        var text = IsTabContent(_store.Nodes.Values.FirstOrDefault(n => n.SafeChildren.Contains(node.Handle))) ? null : node.BadgeText;
        if (text is null)
        {
            if (existing is not null) host.Children.Remove(existing);
            return;
        }
        var badge = MakeBadge(text);
        if (existing is not null && existing.Value == badge.Value) return;
        if (existing is not null) host.Children.Remove(existing);
        badge.HorizontalAlignment = HorizontalAlignment.Right;
        badge.VerticalAlignment = VerticalAlignment.Center;
        badge.Margin = new Thickness(0, 0, 12, 0);
        badge.IsHitTestVisible = false;
        host.Children.Add(badge);
    }

    private void UpdateShadow(TepWinUIWidgetNode node, Decoration d)
    {
        if (d.ShadowHost is not { } host || d.ShadowLayer is not { } layer) return;
        var compositor = ElementCompositionPreview.GetElementVisual(layer).Compositor;
        if (d.ShadowSprite is null)
        {
            d.ShadowSprite = compositor.CreateSpriteVisual();
            d.ShadowSprite.Shadow = compositor.CreateDropShadow();
            ElementCompositionPreview.SetElementChildVisual(layer, d.ShadowSprite);
        }
        var sprite = d.ShadowSprite;
        var shadow = (DropShadow)sprite.Shadow;
        if (node.ShadowRadius is not double radius)
        {
            sprite.IsVisible = false;
            return;
        }

        // SwiftUI's radius is roughly a Gaussian deviation; composition's BlurRadius is the full
        // blur extent, like CSS, so about twice that.
        shadow.BlurRadius = (float)Math.Max(radius * 2, 0);
        shadow.Offset = new Vector3((float)node.ShadowX, (float)node.ShadowY, 0);
        shadow.Color = BrushFrom(node.ShadowHex) is SolidColorBrush sb ? sb.Color : Windows.UI.Color.FromArgb(0x55, 0, 0, 0);
        shadow.Opacity = 1;

        // What casts the shadow: the wrapper's background, or the content's own drawing.
        var wrapper = d.Wrapper;
        var paintsBackground = wrapper.Background is not null || wrapper.BorderBrush is not null;
        FrameworkElement caster = paintsBackground || d.Content is not FrameworkElement c ? wrapper : c;
        if (caster.ActualWidth <= 0 || caster.ActualHeight <= 0 || caster.XamlRoot is null)
        {
            sprite.IsVisible = false;
            return;
        }
        var origin = caster.TransformToVisual(host).TransformPoint(new Windows.Foundation.Point(0, 0));
        var size = new Vector2((float)caster.ActualWidth, (float)caster.ActualHeight);
        if (caster != wrapper && ShrinkHostIn(wrapper) is { } shrinking) size *= (float)shrinking.Scale;
        sprite.Offset = new Vector3((float)origin.X, (float)origin.Y, 0);
        sprite.Size = size;
        sprite.IsVisible = true;
        shadow.Mask = caster switch
        {
            _ when paintsBackground => RoundedMask(compositor, size, wrapper.CornerRadius.TopLeft),
            TextBlock text => text.GetAlphaMask(),
            Image image => image.GetAlphaMask(),
            Microsoft.UI.Xaml.Shapes.Shape shape => shape.GetAlphaMask(),
            Border { Background: not null } border => RoundedMask(compositor, size, border.CornerRadius.TopLeft),
            Panel { Background: not null } panel => RoundedMask(compositor, size, CornerOf(panel)),
            Control { Background: not null } control => RoundedMask(compositor, size, control.CornerRadius.TopLeft),
            _ => ViewMask(compositor, caster, size), // a group: what is drawn in it
        };
    }

    /// <summary>A live picture of a view as a mask brush.</summary>
    private static CompositionBrush ViewMask(Compositor compositor, UIElement view, Vector2 size)
    {
        var surface = compositor.CreateVisualSurface();
        surface.SourceVisual = ElementCompositionPreview.GetElementVisual(view);
        surface.SourceSize = size;
        var brush = compositor.CreateSurfaceBrush(surface);
        brush.Stretch = CompositionStretch.Fill;
        return brush;
    }

    private static double CornerOf(Panel panel) => panel switch
    {
        Grid g => g.CornerRadius.TopLeft,
        StackPanel s => s.CornerRadius.TopLeft,
        _ => 0,
    };

    /// <summary>A black rounded rectangle as a mask brush (capsules and circles clamp the radius).</summary>
    private static CompositionBrush? RoundedMask(Compositor compositor, Vector2 size, double cornerRadius)
    {
        var r = (float)Math.Min(cornerRadius, Math.Min(size.X, size.Y) / 2);
        if (r <= 0) return null;
        var geometry = compositor.CreateRoundedRectangleGeometry();
        geometry.Size = size;
        geometry.CornerRadius = new Vector2(r, r);
        var shape = compositor.CreateSpriteShape(geometry);
        shape.FillBrush = compositor.CreateColorBrush(Colors.Black);
        var visual = compositor.CreateShapeVisual();
        visual.Size = size;
        visual.Shapes.Add(shape);
        var surface = compositor.CreateVisualSurface();
        surface.SourceVisual = visual;
        surface.SourceSize = size;
        var brush = compositor.CreateSurfaceBrush(surface);
        brush.Stretch = CompositionStretch.None;
        return brush;
    }
}
