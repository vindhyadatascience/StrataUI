using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>The title of a page, with its menu right after it. A long title is trimmed, so the menu stays.</summary>
public sealed class TepTitleRow : Panel
{
    private const double Gap = 4;

    public TextBlock Title { get; }

    public TepTitleRow(string? style)
    {
        Title = new TextBlock
        {
            TextTrimming = TextTrimming.CharacterEllipsis,
            TextWrapping = TextWrapping.NoWrap,
        };
        if (style is not null) Title.Style = (Style)Application.Current.Resources[style];
        Children.Add(Title);
        VerticalAlignment = VerticalAlignment.Center;
        HorizontalAlignment = HorizontalAlignment.Left;
    }

    public UIElement? Menu => Children.Count > 1 ? Children[1] : null;

    /// <summary>Only one row can have a menu at a time: take it from the other first.</summary>
    public void SetMenu(UIElement? menu)
    {
        if (ReferenceEquals(Menu, menu)) return;
        if (Children.Count > 1) Children.RemoveAt(1);
        if (menu is not null) Children.Add(menu);
    }

    protected override Size MeasureOverride(Size availableSize)
    {
        double after = 0, height = 0;
        if (Menu is { } menu)
        {
            menu.Measure(availableSize);
            after = Gap + menu.DesiredSize.Width;
            height = menu.DesiredSize.Height;
        }
        Title.Measure(new Size(Math.Max(0, availableSize.Width - after), availableSize.Height));
        return new Size(Title.DesiredSize.Width + after, Math.Max(height, Title.DesiredSize.Height));
    }

    protected override Size ArrangeOverride(Size finalSize)
    {
        var after = Menu is { } menu ? Gap + menu.DesiredSize.Width : 0;
        var width = Math.Max(0, Math.Min(Title.DesiredSize.Width, finalSize.Width - after));
        Title.Arrange(new Rect(0, (finalSize.Height - Title.DesiredSize.Height) / 2, width, Title.DesiredSize.Height));
        if (after > 0)
        {
            var size = Menu!.DesiredSize;
            Menu.Arrange(new Rect(width + Gap, (finalSize.Height - size.Height) / 2, size.Width, size.Height));
        }
        return finalSize;
    }
}
