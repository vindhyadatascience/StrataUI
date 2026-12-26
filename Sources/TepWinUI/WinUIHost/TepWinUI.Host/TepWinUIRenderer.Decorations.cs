using System.Runtime.CompilerServices;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Controls.Primitives;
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
        _decorations.TryGetValue(handle, out var d) ? d.Content
            : _ratioBoxes.TryGetValue(handle, out var box) ? box.Child! : element;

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

    // A TepModifiedViewPanel lays out by itself, without the padding that a Grid would have inside its background.
    private static bool CanDecorateNatively(UIElement element) => element is StackPanel or Grid and not TepModifiedViewPanel or Control or Border;

    /// <summary>
    /// A text, image or icon in a fixed .frame is laid out through a wrapper Border the frame's
    /// size, so it sits at the frame's alignment (center by default) with any padding that came
    /// before the frame inside it, as in SwiftUI. Sized directly, it would draw top-left.
    /// </summary>
    private static bool WantsFrameWrapper(TepWinUIWidgetNode node, UIElement content) =>
        (node.Width is not null || node.Height is not null) &&
        content is TextBlock or RichTextBlock or Image or IconElement ||
        HasPaddingInFrame(node) ||
        content is ProgressRing && (IsRoomy(node.Width) || IsRoomy(node.Height) || IsRoomy(node.MinWidth) || IsRoomy(node.MinHeight));

    /// <summary>
    /// Padding that came before a frame takes its room from the frame. As a Margin it would add to it.
    /// Not around a background that came before the padding: the wrapper would draw that under the padding too.
    /// </summary>
    private static bool HasPaddingInFrame(TepWinUIWidgetNode node) =>
        node is { PaddingInsideFrame: true, Padding: { } padding } && ToThickness(padding) != default &&
        (node.PaddingInsideBackground || !WantsDecoration(node));

    /// <summary>
    /// The room of padding that came after a frame and before a background: the element that draws the background
    /// is larger than the frame by that much. Nothing after a frame with only a maximum, which looks the same as one
    /// that came after the background.
    /// </summary>
    private static Windows.Foundation.Size PaddingAroundFrame(TepWinUIWidgetNode node) =>
        node is { PaddingInsideBackground: true, PaddingInsideFrame: false, Padding: { } padding } &&
        (node.Width is not null || node.Height is not null || node.MinWidth is > 0 || node.MinHeight is > 0)
            ? new(Math.Max(0, padding.Left + padding.Right), Math.Max(0, padding.Top + padding.Bottom)) : new(0, 0);

    /// <summary>
    /// A color, a shape or a button with a bezel paints only itself, so a background under the padding
    /// around it needs a wrapper.
    /// </summary>
    private static bool WantsBackgroundWrapper(TepWinUIWidgetNode node, UIElement content) =>
        (content is Border || (content is ButtonBase && node.FluentButtonStyle != PlainButtonStyleKey)) && node is { PaddingInsideBackground: true, BackgroundHex: not null, Padding: { } padding } && ToThickness(padding) != default;

    /// <summary>One line that gets smaller to fit, in a <see cref="TepShrinkHost"/> inside its wrapper.</summary>
    private static bool WantsShrinking(TepWinUIWidgetNode node, UIElement content) =>
        node is { MinimumScaleFactor: not null, LineLimit: 1, FixedSizeHorizontal: false } && content is TextBlock or RichTextBlock;

    /// <summary>More than a spinner's own size: it sits in such a frame rather than stretching to it.</summary>
    private static bool IsRoomy(double? size) => size > 32;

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
        if (_ratioBoxes.TryGetValue(node.Handle, out var box)) element = box.Child!;
        var hasWrapper = _decorations.TryGetValue(node.Handle, out var decoration);
        var content = hasWrapper ? decoration!.Content : element;

        if (!hasWrapper && (WantsOverlay(node) || WantsActionHost(node, content) || WantsFrameWrapper(node, content) || WantsBackgroundWrapper(node, content) || WantsShrinking(node, content) || (WantsDecoration(node) && !CanDecorateNatively(content))))
        {
            var wrapper = new Border();
            decoration = new Decoration(wrapper, content);
            _decorations[node.Handle] = decoration;
            Rewrap(node.Handle, content, wrapper, attached);
            wrapper.Child = content;
            hasWrapper = true;
        }

        TepActionHost? pressable = null;
        if (hasWrapper)
        {
            // Both hosts stay once made. With 1 as its limit the first changes nothing.
            var wrapper = decoration!.Wrapper;
            if (WantsShrinking(node, content) && ShrinkHostIn(wrapper) is null)
            {
                if (wrapper.Child is TepActionHost around)
                {
                    around.Children.Clear();
                    around.Children.Add(new TepShrinkHost(content));
                }
                else
                {
                    wrapper.Child = null;
                    wrapper.Child = new TepShrinkHost(content);
                }
            }
            if (ShrinkHostIn(wrapper) is { } host) host.Minimum = WantsShrinking(node, content) ? node.MinimumScaleFactor!.Value : 1;
            if (WantsActionHost(node, content) && wrapper.Child is not TepActionHost)
            {
                var view = wrapper.Child;
                wrapper.Child = null;
                wrapper.Child = new TepActionHost(view);
            }
            pressable = wrapper.Child as TepActionHost;
            if (pressable is not null) MoveSpeech(node, content, pressable);
            ApplyWrapper(node, decoration.Wrapper, decoration.Content);
            SyncShadow(node, decoration, attached);
        }
        else if (WantsDecoration(node) || node.CornerRadius is not null)
        {
            ApplyNativeDecoration(node, content);
            _nativelyDecorated.AddOrUpdate(content, content);
        }
        else if (_nativelyDecorated.Remove(content))
        {
            RemoveNativeDecoration(content);
        }
        SyncAccessibilityActions(node, content, pressable);
    }

    private static TepShrinkHost? ShrinkHostIn(Border wrapper) =>
        (wrapper.Child is TepActionHost { Children: [var view] } ? view : wrapper.Child) as TepShrinkHost;

    /// <summary>Panels and controls whose own background or corners a modifier set.</summary>
    private static readonly System.Runtime.CompilerServices.ConditionalWeakTable<UIElement, object> _nativelyDecorated = new();

    private static void RemoveNativeDecoration(UIElement element)
    {
        var (background, padding, corners) = element switch
        {
            StackPanel => (Panel.BackgroundProperty, StackPanel.PaddingProperty, StackPanel.CornerRadiusProperty),
            Grid => (Panel.BackgroundProperty, Grid.PaddingProperty, Grid.CornerRadiusProperty),
            Control => (Control.BackgroundProperty, Control.PaddingProperty, Control.CornerRadiusProperty),
            _ => default,
        };
        if (background is null) return;
        SetOptional(element, background, null);
        SetOptional(element, padding, null);
        if (_requestedRadii.TryGetValue((FrameworkElement)element, out var radius))
        {
            radius.Value = double.NaN; // its own corners again, at any size
            element.ClearValue(corners);
        }
    }

    /// <summary>What applies to a view with all that is drawn around it (see ApplyProperties), for a wrapper it gets.</summary>
    private static void MoveEffects(UIElement element, UIElement wrapper)
    {
        wrapper.Opacity = element.Opacity;
        element.Opacity = 1;
        foreach (var property in new[] { UIElement.IsHitTestVisibleProperty, UIElement.RenderTransformOriginProperty, UIElement.RenderTransformProperty })
        {
            if (!_beforeModifiers.TryGetValue(element, out var set) || !set.ContainsKey(property)) continue;
            var value = element.GetValue(property);
            SetOptional(element, property, null);
            SetOptional(wrapper, property, value);
        }
    }

    /// <summary>Puts a new wrapper where the element was: in its aspect-ratio box, or in the parent.</summary>
    private void Rewrap(ulong handle, UIElement element, UIElement wrapper, bool attached)
    {
        if (_ratioBoxes.TryGetValue(handle, out var box))
        {
            box.Child = wrapper;
            return;
        }
        _elements[handle] = wrapper;
        MoveEffects(element, wrapper);
        if (attached) ReattachToParent(handle, element);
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
        SetCornerRadius(wrapper, node.CornerRadius ?? 0);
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
            var room = PaddingAroundFrame(node);
            MoveSize(fe, wrapper, FrameworkElement.WidthProperty, node.Width + room.Width);
            MoveSize(fe, wrapper, FrameworkElement.HeightProperty, node.Height + room.Height);
            MoveSize(fe, wrapper, FrameworkElement.MinWidthProperty, node.MinWidth + room.Width);
            MoveSize(fe, wrapper, FrameworkElement.MaxWidthProperty, node.MaxWidth + room.Width);
            MoveSize(fe, wrapper, FrameworkElement.MinHeightProperty, node.MinHeight + room.Height);
            MoveSize(fe, wrapper, FrameworkElement.MaxHeightProperty, node.MaxHeight + room.Height);
            // A leaf centers in a frame larger than itself, as in SwiftUI; a container fills the
            // wrapper so its own alignment and greedy children keep working.
            var fills = content is Panel or Border; // shapes and colors fill their frame
            // It sits at the frame's alignment (.frame(…, alignment:)).
            // A button without a frame is as large as its wrapper, which has the size its label asks for.
            var bezel = content is ButtonBase && WantsBackgroundWrapper(node, content);
            var (fillsWidth, fillsHeight) = (fills || (bezel && !FramesWidth(node)), fills || (bezel && !FramesHeight(node)));
            fe.HorizontalAlignment = node.FillMaxWidth || fillsWidth ? FillHorizontal(node, fe) : ToHorizontal(node.FrameHorizontalAlignment);
            fe.VerticalAlignment = node.FillMaxHeight || fillsHeight ? FillVertical(node, fe) : ToVertical(node.FrameVerticalAlignment);
            if (node.FillMaxWidth) wrapper.HorizontalAlignment = HorizontalAlignment.Stretch;
            if (node.FillMaxHeight) wrapper.VerticalAlignment = VerticalAlignment.Stretch;
            // The outermost of the hosts around it sits there instead.
            if (wrapper.Child is Panel host and (TepActionHost or TepShrinkHost))
            {
                (host.HorizontalAlignment, host.VerticalAlignment) = (fe.HorizontalAlignment, fe.VerticalAlignment);
                (fe.HorizontalAlignment, fe.VerticalAlignment) = (HorizontalAlignment.Stretch, VerticalAlignment.Stretch);
            }
        }
    }

    // Requested radii, for elements whose radius follows their size (see SetCornerRadius).
    private static readonly System.Runtime.CompilerServices.ConditionalWeakTable<FrameworkElement, StrongBox<double>> _requestedRadii = new();

    /// <summary>
    /// Sets a corner radius the way SwiftUI draws it: never more than half the shorter side, so
    /// a capsule (or any radius larger than the view) is a pill. WinUI instead stretches an
    /// oversized radius into an ellipse.
    /// </summary>
    internal static void SetCornerRadius(FrameworkElement element, double requested)
    {
        if (!_requestedRadii.TryGetValue(element, out var box))
        {
            if (requested <= 0 && ReadCornerRadius(element) is null or { TopLeft: 0 }) return;
            box = new StrongBox<double>(requested);
            _requestedRadii.Add(element, box);
            element.SizeChanged += (_, _) => ApplyCornerRadius(element, box.Value);
        }
        box.Value = requested;
        ApplyCornerRadius(element, requested);
    }

    private static void ApplyCornerRadius(FrameworkElement element, double requested)
    {
        if (double.IsNaN(requested)) return;
        var shorter = Math.Min(element.ActualWidth, element.ActualHeight);
        var radius = new CornerRadius(shorter > 0 ? Math.Min(requested, shorter / 2) : double.IsInfinity(requested) ? 0 : requested);
        switch (element)
        {
            case Border border when border.CornerRadius != radius: border.CornerRadius = radius; break;
            case StackPanel stack when stack.CornerRadius != radius: stack.CornerRadius = radius; break;
            case Grid grid when grid.CornerRadius != radius: grid.CornerRadius = radius; break;
            case Control control when control.CornerRadius != radius: control.CornerRadius = radius; break;
        }
    }

    private static CornerRadius? ReadCornerRadius(FrameworkElement element) => element switch
    {
        Border border => border.CornerRadius,
        StackPanel stack => stack.CornerRadius,
        Grid grid => grid.CornerRadius,
        Control control => control.CornerRadius,
        _ => null,
    };

    private static void MoveSize(FrameworkElement from, FrameworkElement to, DependencyProperty property, double? value)
    {
        from.ClearValue(property);
        if (value is double v) to.SetValue(property, v);
        else to.ClearValue(property);
    }

    private static void ApplyNativeDecoration(TepWinUIWidgetNode node, UIElement element)
    {
        var background = BrushFrom(node.BackgroundHex);
        var radius = node.CornerRadius ?? 0;
        var insidePadding = node.PaddingInsideBackground && node.Padding is not null;
        switch (element)
        {
            case Border:
                return; // shapes, colors and Borders handle their own fill and corners
            case StackPanel stack:
                SetOptional(stack, Panel.BackgroundProperty, background);
                SetCornerRadius(stack, radius);
                SetOptional(stack, StackPanel.PaddingProperty, insidePadding ? ToThickness(node.Padding) : null);
                if (insidePadding) { stack.Margin = new Thickness(0); }
                break;
            case Grid grid:
                SetOptional(grid, Panel.BackgroundProperty, background);
                SetCornerRadius(grid, radius);
                SetOptional(grid, Grid.PaddingProperty, insidePadding ? ToThickness(node.Padding) : null);
                if (insidePadding) { grid.Margin = new Thickness(0); }
                break;
            case Control control:
                if (background is not null) SetOptional(control, Control.BackgroundProperty, background);
                SetCornerRadius(control, radius);
                SetOptional(control, Control.PaddingProperty, insidePadding ? ToThickness(node.Padding) : null);
                if (insidePadding) { control.Margin = new Thickness(0); }
                break;
        }
    }
}
