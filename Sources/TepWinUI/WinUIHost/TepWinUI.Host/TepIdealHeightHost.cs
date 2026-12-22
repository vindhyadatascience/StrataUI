using Microsoft.UI.Xaml.Controls;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>
/// Hosts a custom Layout's subview: its content is measured with unbounded height, as when a
/// SwiftUI Layout proposes only a width, so views that fill the space they are offered take
/// their ideal height instead of the height the container was last given.
/// </summary>
public sealed class TepIdealHeightHost : Grid
{
    protected override Size MeasureOverride(Size availableSize) =>
        base.MeasureOverride(new Size(availableSize.Width, double.PositiveInfinity));
}
