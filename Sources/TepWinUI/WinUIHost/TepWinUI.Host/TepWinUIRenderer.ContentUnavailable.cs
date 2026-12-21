using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    private const string ContentUnavailableHeaderTag = "tepui-content-unavailable-header";

    /// <summary>
    /// ContentUnavailableView fills the space it is offered and centers an icon, a title and a
    /// dimmed description (or custom label / description / actions views) in a narrow column.
    /// </summary>
    private static Grid CreateContentUnavailable()
    {
        var column = new StackPanel
        {
            Spacing = 12,
            MaxWidth = 480,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
            Padding = new Thickness(24),
        };
        var header = new StackPanel { Tag = ContentUnavailableHeaderTag, Spacing = 8 };
        column.Children.Add(header);
        var host = new Grid();
        host.Children.Add(column);
        return host;
    }

    private static StackPanel ContentUnavailableColumn(Grid host) => (StackPanel)host.Children[0];

    private static void SetContentUnavailableChildren(Grid host, IReadOnlyList<UIElement> children)
    {
        var column = ContentUnavailableColumn(host);
        for (var i = column.Children.Count - 1; i >= 0; i--)
        {
            if (column.Children[i] is not FrameworkElement { Tag: ContentUnavailableHeaderTag }) column.Children.RemoveAt(i);
        }
        foreach (var child in children)
        {
            if (child is FrameworkElement fe) fe.HorizontalAlignment = HorizontalAlignment.Center;
            DetachFromParent(child); // WinUI refuses an element that still has a parent
            column.Children.Add(child);
        }
    }

    private static void ApplyContentUnavailable(TepWinUIWidgetNode node, Grid host)
    {
        var header = (StackPanel)ContentUnavailableColumn(host).Children[0];
        header.Children.Clear();
        // The label/description/actions initializer sends no title; its views are the children.
        if (!string.IsNullOrEmpty(node.Title))
        {
            var secondary = ThemeBrush("TextFillColorSecondaryBrush")!;
            if (!string.IsNullOrEmpty(node.FluentGlyph) || !string.IsNullOrEmpty(node.FluentIcon))
            {
                var symbol = SymbolIcon(node.FluentIcon, node.FluentGlyph);
                symbol.FontSize = 48;
                symbol.Foreground = secondary;
                symbol.HorizontalAlignment = HorizontalAlignment.Center;
                header.Children.Add(symbol);
            }
            header.Children.Add(new TextBlock
            {
                Text = node.Title,
                Style = (Style)Application.Current.Resources["SubtitleTextBlockStyle"],
                TextAlignment = TextAlignment.Center,
                TextWrapping = TextWrapping.Wrap,
                HorizontalAlignment = HorizontalAlignment.Center,
            });
            if (!string.IsNullOrEmpty(node.Subtitle))
            {
                header.Children.Add(new TextBlock
                {
                    Text = node.Subtitle,
                    Foreground = secondary,
                    TextAlignment = TextAlignment.Center,
                    TextWrapping = TextWrapping.Wrap,
                    HorizontalAlignment = HorizontalAlignment.Center,
                });
            }
        }
        header.Visibility = header.Children.Count > 0 ? Visibility.Visible : Visibility.Collapsed;
    }
}
