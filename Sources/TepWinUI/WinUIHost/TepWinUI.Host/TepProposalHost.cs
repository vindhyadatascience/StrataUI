using Microsoft.UI.Xaml.Controls;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>
/// Hosts a ViewThatFits: lays its content out unchanged and reports the width its parent
/// offers it (the proposal SwiftUI decides from), rounded, whenever that width changes.
/// </summary>
public sealed class TepProposalHost : Grid
{
    private double _reported = double.NaN;

    /// <summary>Raised with the newly offered width (finite widths only).</summary>
    public event Action<double>? ProposedWidthChanged;

    protected override Size MeasureOverride(Size availableSize)
    {
        if (!double.IsInfinity(availableSize.Width))
        {
            var width = Math.Round(availableSize.Width);
            if (width != _reported)
            {
                _reported = width;
                ProposedWidthChanged?.Invoke(width);
            }
        }
        return base.MeasureOverride(availableSize);
    }
}
