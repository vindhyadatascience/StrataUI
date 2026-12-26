using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>
/// A view with its <c>.overlay</c> or <c>.background</c>. The view alone decides the size, and the
/// others are offered that size, as in SwiftUI; a plain Grid would be as large as the largest of them.
/// </summary>
internal sealed class TepModifiedViewPanel : Grid
{
    /// <summary>Whether the view is the last child, over its background, rather than the first, under its overlay.</summary>
    public bool IsViewLast { get; init; }

    /// <summary>Marks a GeometryReader: what is in it is made for the size it had, and says nothing about the one it needs.</summary>
    public static readonly DependencyProperty ReportsSizeProperty =
        DependencyProperty.RegisterAttached("ReportsSize", typeof(bool), typeof(TepModifiedViewPanel), new PropertyMetadata(false));

    private UIElement? ViewIn(UIElement[] children) => children.Length == 0 ? null : IsViewLast ? children[^1] : children[0];

    // What the others were last offered, and the view's size by then: a view can take more than it asked for.
    private readonly Dictionary<UIElement, Size> _offers = new();
    private (Size Available, Size Desired, Size Final)? _settled;
    private Size _available;

    protected override Size MeasureOverride(Size available)
    {
        _offers.Clear();
        _available = available;
        var children = this.ChildrenNow();
        if (ViewIn(children) is not { } view) return default;
        view.Measure(available);
        var size = _settled is { } last && last.Available == available && last.Desired == view.DesiredSize ? last.Final : view.DesiredSize;
        foreach (var other in children)
            if (other != view) Offer(other, size);
        return view.DesiredSize;
    }

    protected override Size ArrangeOverride(Size final)
    {
        var children = this.ChildrenNow();
        if (ViewIn(children) is not { } view) return final;
        view.Arrange(new Rect(0, 0, final.Width, final.Height));
        var margin = (view as FrameworkElement)?.Margin ?? default;
        var box = new Rect(view.ActualOffset.X - margin.Left, view.ActualOffset.Y - margin.Top,
            view.RenderSize.Width + margin.Left + margin.Right, view.RenderSize.Height + margin.Top + margin.Bottom);
        var size = new Size(box.Width, box.Height);
        _settled = (_available, view.DesiredSize, size);
        foreach (var other in children)
        {
            if (other == view) continue;
            Offer(other, size);
            // One with a larger size of its own reaches past the view, on the sides that its alignment leaves.
            double width = Math.Max(box.Width, other.DesiredSize.Width), height = Math.Max(box.Height, other.DesiredSize.Height);
            var (x, y) = other is FrameworkElement fe ? (Fraction(fe.HorizontalAlignment), Fraction(fe.VerticalAlignment)) : (0.5, 0.5);
            other.Arrange(new Rect(box.X + (box.Width - width) * x, box.Y + (box.Height - height) * y, width, height));
        }
        return final;
    }

    /// <summary>Offers the view's size, or the fixed sizes in the other if they need more: WinUI would cut them off.</summary>
    private void Offer(UIElement other, Size size)
    {
        if (_offers.TryGetValue(other, out var last) && Math.Abs(last.Width - size.Width) < 0.5 && Math.Abs(last.Height - size.Height) < 0.5) return;
        _offers[other] = size;
        var least = Fixed(other);
        other.Measure(new Size(Math.Max(size.Width, least.Width), Math.Max(size.Height, least.Height)));
    }

    /// <summary>
    /// The size that the fixed frames in a view come to; texts and views that fill have none.
    /// Not a Size, which can't be negative: a margin can.
    /// </summary>
    private static (double Width, double Height) Fixed(UIElement element)
    {
        if (element is not FrameworkElement { Visibility: Visibility.Visible } fe) return default;
        var (width, height, margin) = (fe.Width, fe.Height, fe.Margin);
        if (double.IsNaN(width) || double.IsNaN(height))
        {
            var inner = FixedInside(fe);
            if (double.IsNaN(width)) width = Math.Max(inner.Width, fe.MinWidth);
            if (double.IsNaN(height)) height = Math.Max(inner.Height, fe.MinHeight);
        }
        return (width + margin.Left + margin.Right, height + margin.Top + margin.Bottom);
    }

    private static (double Width, double Height) FixedInside(FrameworkElement element)
    {
        if ((bool)element.GetValue(ReportsSizeProperty)) return default;
        if (element is Border { Child: { } child } border)
        {
            var (inner, padding) = (Fixed(child), border.Padding);
            return (inner.Width + padding.Left + padding.Right, inner.Height + padding.Top + padding.Bottom);
        }
        if (element is not Panel panel) return default;
        var children = panel.ChildrenNow();
        if (panel is TepModifiedViewPanel modified && modified.ViewIn(children) is { } view) return Fixed(view);
        double widest = 0, tallest = 0, widths = 0, heights = 0;
        foreach (var each in children)
        {
            var size = Fixed(each);
            (widest, tallest) = (Math.Max(widest, size.Width), Math.Max(tallest, size.Height));
            (widths, heights) = (widths + size.Width, heights + size.Height);
        }
        if (panel is not TepStackLayoutPanel stack) return (widest, tallest);
        var spacing = stack.Spacing * Math.Max(0, children.Count(c => c.Visibility == Visibility.Visible) - 1);
        return stack.Orientation == Orientation.Horizontal ? (widths + spacing, tallest) : (widest, heights + spacing);
    }

    private static double Fraction(HorizontalAlignment alignment) => alignment switch { HorizontalAlignment.Left => 0, HorizontalAlignment.Right => 1, _ => 0.5 };

    private static double Fraction(VerticalAlignment alignment) => alignment switch { VerticalAlignment.Top => 0, VerticalAlignment.Bottom => 1, _ => 0.5 };
}
