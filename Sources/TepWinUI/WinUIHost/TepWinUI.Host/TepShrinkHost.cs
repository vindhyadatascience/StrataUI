using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>
/// One line of text that gets smaller to fit (<c>.minimumScaleFactor</c>). It asks for its whole
/// width, so it grows back. Past the smallest scale the text ends in an ellipsis. A Viewbox has no such limit.
/// </summary>
internal sealed class TepShrinkHost : Panel
{
    private readonly ScaleTransform _scale = new();
    private double _minimum = 1;

    public TepShrinkHost(UIElement text)
    {
        Children.Add(text);
        RenderTransform = _scale; // the text's own is for .scaleEffect and the like
    }

    /// <summary>How much smaller the text is now.</summary>
    public double Scale => _scale.ScaleX;

    public double Minimum
    {
        get => _minimum;
        set
        {
            if (_minimum == value) return;
            _minimum = value;
            InvalidateMeasure();
        }
    }

    protected override Size MeasureOverride(Size available)
    {
        if (Children is not [var text]) return default;
        text.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
        var whole = text.DesiredSize;
        // The height counts too: a frame may be lower than the line.
        var scale = Math.Min(1, Math.Min(Ratio(available.Width, whole.Width), Ratio(available.Height, whole.Height)));
        if (scale < _minimum)
        {
            scale = _minimum;
            text.Measure(new Size(available.Width / scale, double.PositiveInfinity));
        }
        _scale.ScaleX = _scale.ScaleY = scale;
        return new Size(Math.Min(text.DesiredSize.Width * scale, available.Width), text.DesiredSize.Height * scale);
    }

    private static double Ratio(double available, double wanted) => wanted > 0 ? available / wanted : 1;

    protected override Size ArrangeOverride(Size final)
    {
        if (Children is [var text]) text.Arrange(new Rect(0, 0, final.Width / _scale.ScaleX, final.Height / _scale.ScaleY));
        return final;
    }
}
