using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    private sealed record Decoration(Border Wrapper, UIElement Content)
    {
        /// <summary>With .shadow: a Grid holding the shadow layer behind the wrapper (see Shadows.cs).</summary>
        public Grid? ShadowHost { get; set; }
        public Canvas? ShadowLayer { get; set; }
        public Microsoft.UI.Composition.SpriteVisual? ShadowSprite { get; set; }
    }

    // Views with .background / .border that can't paint one themselves (TextBlock, Image, icons,
    // and panels without Padding/CornerRadius such as the stack layout panel) are laid out through
    // a wrapper Border; _elements maps their handle to the wrapper.
    private readonly Dictionary<ulong, Decoration> _decorations = new();

    /// <summary>The element that renders the node's own content (inside any decoration wrapper).</summary>
    private UIElement ContentElementOf(ulong handle, UIElement element) =>
        _decorations.TryGetValue(handle, out var d) ? d.Content : element;

    /// <summary>Looks up the element that holds a node's content (its children), skipping any wrapper.</summary>
    private bool TryGetContentElement(ulong handle, out UIElement element)
    {
        if (_elements.TryGetValue(handle, out var el))
        {
            element = ContentElementOf(handle, el);
            return true;
        }
        element = null!;
        return false;
    }

    private static bool CanDecorateNatively(UIElement element) => element is StackPanel or Grid or Control or Border;

    /// <summary>
    /// A text, image or icon in a fixed .frame is laid out through a wrapper Border the frame's
    /// size, so it sits at the frame's alignment (center by default) with any padding that came
    /// before the frame inside it, as in SwiftUI. Sized directly, it would draw top-left.
    /// </summary>
    private static bool WantsFrameWrapper(TepWinUIWidgetNode node, UIElement content) =>
        (node.Width is not null || node.Height is not null) &&
        content is TextBlock or RichTextBlock or Image or IconElement;

    private static bool WantsDecoration(TepWinUIWidgetNode node) =>
        node.BackgroundHex is not null || (node.BorderHex is not null && node.BorderWidth is > 0);

    /// <summary>
    /// SwiftUI's .background / .cornerRadius / .border apply to any view. Panels and controls take
    /// them directly; other elements get a wrapper Border, created the first time they need one.
    /// <paramref name="attached"/> is false while the node is being created (no parent yet).
    /// </summary>
    private void SyncDecoration(TepWinUIWidgetNode node, bool attached)
    {
        if (!_elements.TryGetValue(node.Handle, out var element)) return;
        var hasWrapper = _decorations.TryGetValue(node.Handle, out var decoration);
        var content = hasWrapper ? decoration!.Content : element;

        if (!hasWrapper && (WantsOverlay(node) || WantsFrameWrapper(node, content) || (WantsDecoration(node) && !CanDecorateNatively(content))))
        {
            var wrapper = new Border();
            decoration = new Decoration(wrapper, content);
            _decorations[node.Handle] = decoration;
            _elements[node.Handle] = wrapper;
            if (attached) ReattachToParent(node.Handle, content);
            wrapper.Child = content;
            hasWrapper = true;
        }

        if (hasWrapper)
        {
            ApplyWrapper(node, decoration!.Wrapper, decoration.Content);
            SyncShadow(node, decoration, attached);
        }
        else if (WantsDecoration(node) || node.CornerRadius is not null) ApplyNativeDecoration(node, content);
    }

    /// <summary>Swaps a newly wrapped element for its wrapper in the parent (or as the root).</summary>
    private void ReattachToParent(ulong handle, UIElement content)
    {
        switch ((content as FrameworkElement)?.Parent)
        {
            case Panel p: p.Children.Remove(content); break;
            case Border b: b.Child = null; break;
            case ContentControl c: c.Content = null; break;
        }
        var parent = _store.Nodes.Values.FirstOrDefault(n => n.SafeChildren.Contains(handle));
        if (parent is not null)
        {
            // The parent's own child list is rebuilt from _elements (now the wrapper). WinUI
            // reports Parent == null for children of a panel outside the tree, so this also
            // clears the content out of such a parent.
            OnChildrenChanged(parent.Handle, parent.SafeChildren);
        }
        else if (_store.RootHandle == handle)
        {
            RootElementChanged?.Invoke(CurrentRootElement);
        }
    }

    private static Thickness ToThickness(TepWinUIInsets? pad) =>
        pad is { } p ? new Thickness(p.Left, p.Top, p.Right, p.Bottom) : new Thickness(0);

    private static void ApplyWrapper(TepWinUIWidgetNode node, Border wrapper, UIElement content)
    {
        // Padding before .background or a fixed .frame is inside it (Border.Padding), after them
        // outside (Margin).
        var pad = ToThickness(node.Padding);
        var inside = node.PaddingInsideBackground || node.PaddingInsideFrame;
        wrapper.Padding = inside ? pad : new Thickness(0);
        wrapper.Margin = inside ? new Thickness(0) : pad;
        wrapper.Background = BrushFrom(node.BackgroundHex);
        wrapper.CornerRadius = new CornerRadius(node.CornerRadius ?? 0);
        if (BrushFrom(node.BorderHex) is { } borderBrush && node.BorderWidth is double bw)
        {
            wrapper.BorderBrush = borderBrush;
            wrapper.BorderThickness = new Thickness(bw);
        }
        else
        {
            wrapper.BorderBrush = null;
            wrapper.BorderThickness = new Thickness(0);
        }

        // The wrapper is what the parent lays out: frame sizes move to it from the content.
        if (content is FrameworkElement fe)
        {
            fe.Margin = new Thickness(0);
            MoveSize(fe, wrapper, FrameworkElement.WidthProperty, node.Width);
            MoveSize(fe, wrapper, FrameworkElement.HeightProperty, node.Height);
            MoveSize(fe, wrapper, FrameworkElement.MinWidthProperty, node.MinWidth);
            MoveSize(fe, wrapper, FrameworkElement.MaxWidthProperty, node.MaxWidth);
            MoveSize(fe, wrapper, FrameworkElement.MinHeightProperty, node.MinHeight);
            MoveSize(fe, wrapper, FrameworkElement.MaxHeightProperty, node.MaxHeight);
            // A leaf centers in a frame larger than itself, as in SwiftUI; a container fills the
            // wrapper so its own alignment and greedy children keep working.
            var fills = content is Panel or Border; // shapes and colors fill their frame
            // It sits at the frame's alignment (.frame(…, alignment:)).
            fe.HorizontalAlignment = node.FillMaxWidth || fills ? HorizontalAlignment.Stretch : ToHorizontal(node.FrameHorizontalAlignment);
            fe.VerticalAlignment = node.FillMaxHeight || fills ? VerticalAlignment.Stretch : ToVertical(node.FrameVerticalAlignment);
            if (node.FillMaxWidth) wrapper.HorizontalAlignment = HorizontalAlignment.Stretch;
            if (node.FillMaxHeight) wrapper.VerticalAlignment = VerticalAlignment.Stretch;
        }
    }

    private static void MoveSize(FrameworkElement from, FrameworkElement to, DependencyProperty property, double? value)
    {
        from.ClearValue(property);
        if (value is double v) to.SetValue(property, v);
        else to.ClearValue(property);
    }

    private static void ApplyNativeDecoration(TepWinUIWidgetNode node, UIElement element)
    {
        var background = BrushFrom(node.BackgroundHex);
        var radius = new CornerRadius(node.CornerRadius ?? 0);
        var insidePadding = node.PaddingInsideBackground && node.Padding is not null;
        switch (element)
        {
            case Border:
                return; // shapes, colors and Borders handle their own fill and corners
            case StackPanel stack:
                if (background is not null) stack.Background = background;
                stack.CornerRadius = radius;
                if (insidePadding) { stack.Padding = ToThickness(node.Padding); stack.Margin = new Thickness(0); }
                break;
            case Grid grid:
                if (background is not null) grid.Background = background;
                grid.CornerRadius = radius;
                if (insidePadding) { grid.Padding = ToThickness(node.Padding); grid.Margin = new Thickness(0); }
                break;
            case Control control:
                if (background is not null) control.Background = background;
                control.CornerRadius = radius;
                if (insidePadding) { control.Padding = ToThickness(node.Padding); control.Margin = new Thickness(0); }
                break;
        }
    }
}
