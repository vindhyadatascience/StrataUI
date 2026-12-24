using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using TepWinUI.Host;

namespace TepWinUI.Harness;

/// <summary>
/// The example of docs/AppleFrameworks.md: a whole page in C#. Swift says which customer it shows;
/// the note that a person types is the page's own until they save it.
/// </summary>
public sealed class CustomerPage : UserControl
{
    private readonly TextBlock _name = new() { Style = (Style)Application.Current.Resources["TitleTextBlockStyle"] };
    private readonly TextBox _note = new() { Header = "Note", AcceptsReturn = true, VerticalAlignment = VerticalAlignment.Stretch };
    private readonly DispatcherTimer _clock = new() { Interval = TimeSpan.FromSeconds(1) };

    private CustomerPage(Action<string> send)
    {
        var save = new Button { Content = "Save note" };
        save.Click += (_, _) => send(_note.Text);
        _clock.Start();

        var page = new Grid { RowSpacing = 12 };
        page.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        page.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
        page.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        Grid.SetRow(_note, 1);
        Grid.SetRow(save, 2);
        page.Children.Add(_name);
        page.Children.Add(_note);
        page.Children.Add(save);
        Content = page;
    }

    public static void Register() => TepWinUINativeViews.Register(
        "CustomerPage",
        make: send => new CustomerPage(send),
        update: (page, data) => page._name.Text = data["name"],
        close: page => page._clock.Stop());

    internal bool IsOpen => _clock.IsEnabled;
    internal TextBox Note => _note;
}
