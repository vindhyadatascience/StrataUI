using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>
/// The box of a <c>.frame</c> around a view that has a frame of its own. A child that fills the
/// box up to a maximum size sits at the box's alignment, where WinUI would center it:
/// <c>.frame(maxWidth: 560).frame(maxWidth: .infinity, alignment: .leading)</c>.
/// </summary>
public sealed class TepFrameBox : Grid
{
    /// <summary>Where such a child sits: 0 at the leading edge or top, 0.5 in the middle, 1 at the far end.</summary>
    public (double X, double Y) Position { get; private set; } = (0.5, 0.5);

    public void SetPosition(double x, double y)
    {
        if (Position == (x, y)) return;
        Position = (x, y);
        InvalidateArrange();
    }

    protected override Size ArrangeOverride(Size finalSize)
    {
        var size = base.ArrangeOverride(finalSize);
        foreach (var child in this.ChildrenNow().OfType<FrameworkElement>())
        {
            var width = child.HorizontalAlignment == HorizontalAlignment.Stretch
                ? Math.Min(finalSize.Width, child.MaxWidth + child.Margin.Left + child.Margin.Right) : finalSize.Width;
            var height = child.VerticalAlignment == VerticalAlignment.Stretch
                ? Math.Min(finalSize.Height, child.MaxHeight + child.Margin.Top + child.Margin.Bottom) : finalSize.Height;
            if (width < finalSize.Width || height < finalSize.Height)
                child.Arrange(new Rect((finalSize.Width - width) * Position.X, (finalSize.Height - height) * Position.Y, width, height));
        }
        return size;
    }
}
