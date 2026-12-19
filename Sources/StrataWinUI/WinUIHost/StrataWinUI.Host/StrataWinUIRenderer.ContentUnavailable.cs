using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using StrataWinUI.Core;

namespace StrataWinUI.Host;

public sealed partial class StrataWinUIRenderer
{
    private const string ContentUnavailableHeaderTag = "strata-content-unavailable-header";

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
            column.Children.Add(child);
        }
    }

    private static void ApplyContentUnavailable(StrataWinUIWidgetNode node, Grid host)
    {
        var header = (StackPanel)ContentUnavailableColumn(host).Children[0];
        header.Children.Clear();
        // The label/description/actions initializer sends no title; its views are the children.
        if (!string.IsNullOrEmpty(node.Title))
        {
            var secondary = (Brush)Application.Current.Resources["TextFillColorSecondaryBrush"];
            if (!string.IsNullOrEmpty(node.FluentGlyph))
            {
                header.Children.Add(new FontIcon
                {
                    FontFamily = new FontFamily("Segoe Fluent Icons"),
                    Glyph = node.FluentGlyph,
                    FontSize = 48,
                    Foreground = secondary,
                    HorizontalAlignment = HorizontalAlignment.Center,
                });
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
