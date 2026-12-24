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

    private UIElement? View => Children.Count == 0 ? null : IsViewLast ? Children[^1] : Children[0];

    protected override Size MeasureOverride(Size available)
    {
        if (View is not { } view) return default;
        view.Measure(available);
        var size = view.DesiredSize;
        foreach (var other in Children)
            if (other != view) other.Measure(Offer(other, size));
        return size;
    }

    protected override Size ArrangeOverride(Size final)
    {
        if (View is not { } view) return final;
        view.Arrange(new Rect(0, 0, final.Width, final.Height));
        // Where the view is by now: it can be smaller than its slot, or take more than it asked for.
        var (box, margin) = (new Rect(view.ActualOffset.X, view.ActualOffset.Y, view.RenderSize.Width, view.RenderSize.Height), (view as FrameworkElement)?.Margin ?? default);
        box = new Rect(box.X - margin.Left, box.Y - margin.Top, box.Width + margin.Left + margin.Right, box.Height + margin.Top + margin.Bottom);
        foreach (var other in Children)
        {
            if (other == view) continue;
            other.Measure(Offer(other, new Size(box.Width, box.Height)));
            // One with a larger size of its own reaches past the view, on the sides that its alignment leaves.
            double width = Math.Max(box.Width, other.DesiredSize.Width), height = Math.Max(box.Height, other.DesiredSize.Height);
            var (x, y) = other is FrameworkElement fe ? (Fraction(fe.HorizontalAlignment), Fraction(fe.VerticalAlignment)) : (0.5, 0.5);
            other.Arrange(new Rect(box.X + (box.Width - width) * x, box.Y + (box.Height - height) * y, width, height));
        }
        return final;
    }

    /// <summary>A fixed size is not cut off by a smaller offer.</summary>
    private static Size Offer(UIElement other, Size size)
    {
        if (other is not FrameworkElement fe) return size;
        double Longest(double offer, double length, double least, double margins) =>
            Math.Max(offer, (double.IsNaN(length) ? least : Math.Max(length, least)) + margins);
        return new Size(
            Longest(size.Width, fe.Width, fe.MinWidth, fe.Margin.Left + fe.Margin.Right),
            Longest(size.Height, fe.Height, fe.MinHeight, fe.Margin.Top + fe.Margin.Bottom));
    }

    private static double Fraction(HorizontalAlignment alignment) => alignment switch { HorizontalAlignment.Left => 0, HorizontalAlignment.Right => 1, _ => 0.5 };

    private static double Fraction(VerticalAlignment alignment) => alignment switch { VerticalAlignment.Top => 0, VerticalAlignment.Bottom => 1, _ => 0.5 };
}
