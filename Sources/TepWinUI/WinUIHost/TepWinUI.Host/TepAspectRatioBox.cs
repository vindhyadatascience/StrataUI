using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>
/// The box of <c>.aspectRatio(_, contentMode: .fit)</c> around a view that takes all the space it
/// is offered (a shape, Canvas, GeometryReader or a stack of them). The view gets the largest size
/// of that ratio within the offer, and the box is no larger. If one side of the offer is unlimited,
/// as in a ScrollView, it follows from the other.
/// </summary>
public sealed class TepAspectRatioBox : Panel
{
    private double? _ratio;
    private (double X, double Y) _position = (0.5, 0.5);

    /// <summary>Width over height; null for a view with a size of its own, which the box leaves as it is.</summary>
    public double? Ratio
    {
        get => _ratio;
        set { if (_ratio != value) { _ratio = value; InvalidateMeasure(); } }
    }

    public UIElement? Child
    {
        get => Children.FirstOrDefault();
        set
        {
            Children.Clear();
            if (value is not null) Children.Add(value);
        }
    }

    /// <summary>Where the view sits in a frame larger than it, as in <see cref="TepFrameBox"/>.</summary>
    public void SetPosition(double x, double y)
    {
        if (_position == (x, y)) return;
        _position = (x, y);
        InvalidateArrange();
    }

    private Size? _held;

    /// <summary>
    /// The size the view was drawn for, while the app has yet to draw it for a new one: the view
    /// keeps it, and is shown scaled to the box. Null lays the view out in the box as it is.
    /// </summary>
    public Size? Held
    {
        get => _held;
        set
        {
            if (_held == value) return;
            _held = value;
            if (value is null) Scale(1);
            InvalidateMeasure();
        }
    }

    // The visual, not the element: layout and hit testing keep the view's own transform.
    private void Scale(double scale)
    {
        if (Child is { } child)
            Microsoft.UI.Xaml.Hosting.ElementCompositionPreview.GetElementVisual(child).Scale = new System.Numerics.Vector3((float)scale, (float)scale, 1);
    }

    private static readonly Size IdealSize = new(10, 10); // of a shape that is offered no size at all

    private Size Fitted(Size offer, double ratio)
    {
        var margin = Child is FrameworkElement fe ? fe.Margin : default;
        double across = margin.Left + margin.Right, down = margin.Top + margin.Bottom;
        double width = Math.Max(0, offer.Width - across), height = Math.Max(0, offer.Height - down);
        if (double.IsInfinity(width) && double.IsInfinity(height)) width = IdealSize.Width;
        if (width > height * ratio) width = height * ratio;
        else height = width / ratio;
        return new Size(width + across, height + down);
    }

    protected override Size MeasureOverride(Size availableSize)
    {
        if (Child is not { } child) return new Size(0, 0);
        var size = Ratio is double ratio ? Fitted(availableSize, ratio) : availableSize;
        child.Measure(Held is { } held && Ratio is not null ? held : size);
        return Ratio is null ? child.DesiredSize : size;
    }

    protected override Size ArrangeOverride(Size finalSize)
    {
        if (Child is not { } child) return finalSize;
        var size = Ratio is double ratio ? Fitted(finalSize, ratio) : finalSize;
        var origin = new Point((finalSize.Width - size.Width) * _position.X, (finalSize.Height - size.Height) * _position.Y);
        if (Held is { } held && Ratio is not null)
        {
            child.Arrange(new Rect(origin, held));
            Scale(size.Width / held.Width);
            return finalSize;
        }
        child.Arrange(new Rect(origin, size));
        return finalSize;
    }
}
