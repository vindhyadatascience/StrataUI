using System;
using Microsoft.UI.Input;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;

namespace TepWinUI;

/// <summary>
/// <c>.tabViewStyle(.page)</c>: the shown page, over a dot for each. A finger moves to the next page
/// by swiping; the mouse and the keyboard use the dots. Only the shown page exists, so it does not
/// follow the finger.
/// </summary>
public sealed class TepPageHost : Grid
{
    private const double SwipeDistance = 48;

    private readonly Border _page = new();
    private readonly Border _behindDots = new() { HorizontalAlignment = HorizontalAlignment.Center, CornerRadius = new CornerRadius(12) };
    private readonly PipsPager _dots = new()
    {
        PreviousButtonVisibility = PipsPagerButtonVisibility.VisibleOnPointerOver,
        NextButtonVisibility = PipsPagerButtonVisibility.VisibleOnPointerOver,
    };

    public TepPageHost(Action<int> choose)
    {
        RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
        RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        SetRow(_behindDots, 1);
        _behindDots.Child = _dots;
        Children.Add(_page);
        Children.Add(_behindDots);
        Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent); // a swipe may begin anywhere

        _dots.SelectedIndexChanged += (_, _) => choose(_dots.SelectedPageIndex);
        // With `System`, a list in the page still scrolls up and down.
        ManipulationMode = ManipulationModes.TranslateX | ManipulationModes.TranslateRailsX | ManipulationModes.System;
        ManipulationCompleted += (_, e) =>
        {
            var moved = e.Cumulative.Translation.X * (FlowDirection == FlowDirection.RightToLeft ? -1 : 1);
            if (e.PointerDeviceType == PointerDeviceType.Mouse || Math.Abs(moved) < SwipeDistance) return;
            var next = _dots.SelectedPageIndex + (moved < 0 ? 1 : -1);
            if (next >= 0 && next < _dots.NumberOfPages) _dots.SelectedPageIndex = next;
        };
    }

    public UIElement? Page
    {
        get => _page.Child;
        set { if (!ReferenceEquals(_page.Child, value)) _page.Child = value; }
    }

    /// <param name="dots">"never", "always" or "background".</param>
    public void Update(int count, int shown, string? dots, Brush? background)
    {
        _dots.NumberOfPages = count;
        if (shown >= 0 && shown < count) _dots.SelectedPageIndex = shown;
        _behindDots.Visibility = dots == "never" ? Visibility.Collapsed : Visibility.Visible;
        _behindDots.Background = dots == "background" ? background : null;
    }
}
