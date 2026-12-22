using System.Runtime.CompilerServices;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>
/// A toolbar's command row: leading, principal and trailing items. When they don't all fit, its
/// buttons that have an icon and a title show only the icon, with the title as their tooltip.
/// </summary>
public sealed class TepToolbarRow : Grid
{
    /// <summary>The most of a page's title that is kept before the buttons drop theirs.</summary>
    private const double TitleRoom = 160;

    private static readonly ConditionalWeakTable<UIElement, string> CompactTips = new();

    // Titles hidden for now, with the width each needs, its spacing included.
    private readonly Dictionary<TextBlock, (ContentControl Button, double Width)> _hidden = new();

    /// <summary>The title a button shows as its tooltip while it is only an icon.</summary>
    public static string? CompactTip(UIElement element) => CompactTips.TryGetValue(element, out var tip) ? tip : null;

    protected override Size MeasureOverride(Size availableSize)
    {
        if (!double.IsInfinity(availableSize.Width)) Fit(availableSize);
        return base.MeasureOverride(availableSize);
    }

    /// <summary>The principal items sit in the middle of the row, or as near to it as the others allow.</summary>
    protected override Size ArrangeOverride(Size finalSize)
    {
        var size = base.ArrangeOverride(finalSize);
        if (Children is [StackPanel leading, StackPanel { Children.Count: > 0 } principal, StackPanel trailing])
        {
            var width = principal.DesiredSize.Width;
            var from = leading.Children.Count > 0 ? leading.DesiredSize.Width + 8 : 0;
            var to = size.Width - width - (trailing.Children.Count > 0 ? trailing.DesiredSize.Width + 8 : 0);
            principal.Arrange(new Rect(Math.Max(from, Math.Min(to, (size.Width - width) / 2)), 0, width, size.Height));
        }
        return size;
    }

    private void Fit(Size available)
    {
        var titles = Children.OfType<StackPanel>().SelectMany(slot => slot.Children).SelectMany(item => TitledButtons(item, null, 0)).ToList();
        foreach (var gone in _hidden.Keys.Where(t => titles.All(found => found.Title != t)).ToList()) Show(gone);

        double needed = 0;
        foreach (var slot in Children.OfType<StackPanel>())
        {
            slot.Measure(new Size(double.PositiveInfinity, available.Height));
            var isTitle = slot.Orientation == Orientation.Vertical; // SetBarTitled
            needed += isTitle ? Math.Min(slot.DesiredSize.Width, TitleRoom) + 12 : slot.DesiredSize.Width;
        }
        needed += _hidden.Values.Sum(h => h.Width);

        if (needed <= available.Width)
        {
            foreach (var title in _hidden.Keys.ToList()) Show(title);
            return;
        }
        foreach (var (button, title, spacing) in titles)
        {
            if (_hidden.ContainsKey(title)) continue;
            _hidden[title] = (button, title.DesiredSize.Width + spacing);
            title.Visibility = Visibility.Collapsed;
            if (ToolTipService.GetToolTip(button) is not null) continue; // the app's own
            CompactTips.AddOrUpdate(button, title.Text);
            ToolTipService.SetToolTip(button, title.Text);
        }
    }

    private void Show(TextBlock title)
    {
        if (!_hidden.Remove(title, out var was)) return;
        title.Visibility = Visibility.Visible;
        if (CompactTip(was.Button) is not { } tip) return;
        CompactTips.Remove(was.Button);
        if (ToolTipService.GetToolTip(was.Button) as string == tip) was.Button.ClearValue(ToolTipService.ToolTipProperty);
    }

    /// <summary>The buttons in an item whose label is an icon followed by a text.</summary>
    private static IEnumerable<(ContentControl Button, TextBlock Title, double Spacing)> TitledButtons(object? item, ContentControl? button, int depth)
    {
        if (depth > 12) yield break;
        if (button is not null && item is TepStackLayoutPanel { Orientation: Orientation.Horizontal, Children: [not TextBlock, TextBlock title] } label)
        {
            yield return (button, title, label.Spacing);
            yield break;
        }
        IEnumerable<object?> inside = item switch
        {
            Button or DropDownButton => new[] { ((ContentControl)item).Content },
            Panel panel => panel.Children,
            Border border => new object?[] { border.Child },
            _ => Array.Empty<object?>(),
        };
        var owner = item is Button or DropDownButton ? (ContentControl)item : button;
        foreach (var child in inside)
        {
            foreach (var found in TitledButtons(child, owner, depth + 1)) yield return found;
        }
    }
}
