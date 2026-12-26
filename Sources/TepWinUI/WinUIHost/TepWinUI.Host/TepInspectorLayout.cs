using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>A view with an <c>.inspector</c>: the panel is at the end, and the view has the rest of the room.</summary>
public sealed class TepInspectorLayout : Panel
{
    private const double DefaultWidth = 270;

    private double _panelWidth = DefaultWidth;

    public Border Rule { get; } = new() { Width = 1 };

    /// <summary>The view, and the panel while it is presented.</summary>
    public void SetParts(IReadOnlyList<UIElement> parts, Action<UIElement> detach)
    {
        var wanted = parts.Count > 1 ? new List<UIElement> { parts[0], parts[1], Rule } : parts.ToList();
        if (Children.SequenceEqual(wanted)) return;
        foreach (var gone in Children.Except(wanted).ToList()) Children.Remove(gone);
        for (var i = 0; i < wanted.Count; i++)
        {
            if (i < Children.Count && ReferenceEquals(Children[i], wanted[i])) continue;
            if (!Children.Remove(wanted[i])) detach(wanted[i]);
            Children.Insert(i, wanted[i]);
        }
    }

    public void SetPanelWidth(double? width)
    {
        var wanted = width is > 0 ? width.Value : DefaultWidth;
        if (wanted == _panelWidth) return;
        _panelWidth = wanted;
        InvalidateMeasure();
    }

    private bool HasPanel => Children.Count > 1;

    /// <summary>In a narrow window the view keeps half of it.</summary>
    private double PanelWidthIn(double width) => HasPanel ? Math.Min(_panelWidth, width / 2) : 0;

    protected override Size MeasureOverride(Size availableSize)
    {
        if (Children.Count == 0) return default;
        var panel = PanelWidthIn(availableSize.Width);
        var rule = HasPanel ? Rule.Width : 0;
        Children[0].Measure(new Size(Math.Max(0, availableSize.Width - panel - rule), availableSize.Height));
        var size = Children[0].DesiredSize;
        if (!HasPanel) return size;
        Children[1].Measure(new Size(panel, availableSize.Height));
        Rule.Measure(new Size(rule, availableSize.Height));
        return new Size(size.Width + rule + panel, Math.Max(size.Height, Children[1].DesiredSize.Height));
    }

    protected override Size ArrangeOverride(Size finalSize)
    {
        if (Children.Count == 0) return finalSize;
        var panel = PanelWidthIn(finalSize.Width);
        var rule = HasPanel ? Rule.Width : 0;
        var rest = Math.Max(0, finalSize.Width - panel - rule);
        Children[0].Arrange(new Rect(0, 0, rest, finalSize.Height));
        if (!HasPanel) return finalSize;
        Rule.Arrange(new Rect(rest, 0, rule, finalSize.Height));
        Children[1].Arrange(new Rect(rest + rule, 0, panel, finalSize.Height));
        return finalSize;
    }
}
