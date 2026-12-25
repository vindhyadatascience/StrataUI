using System;
using System.Collections.Generic;
using System.Linq;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Controls.Primitives;
using Microsoft.UI.Xaml.Data;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Shapes;
using TepWinUI.Core;

namespace TepWinUI;

/// <summary>
/// The native slider, which also tells when its thumb is taken and let go, and has what only
/// SwiftUI's has: marks at any values, some with a label, a filled part that starts at a value in
/// the track, bounds inside the range, and no thumb.
/// </summary>
public sealed class TepSlider : Slider
{
    private const double MarksTop = 4, MarkHeight = 4;

    private readonly Action<bool> _held;
    private readonly Canvas _marks = new() { IsHitTestVisible = false };
    private readonly Rectangle _filled = new() { IsHitTestVisible = false, HorizontalAlignment = HorizontalAlignment.Left, RadiusX = 2, RadiusY = 2 };
    private readonly List<(double Value, FrameworkElement Mark)> _placed = new();
    private TepWinUISliderDetails? _details;
    private Grid? _track;
    private Rectangle? _line, _decrease;
    private FrameworkElement? _thumb;
    private bool _isHeld;

    public TepSlider(Action<bool> held)
    {
        _held = held;
        ValueChanged += (_, _) => PlaceFilled();
    }

    /// <summary>The nearest value inside the bounds that can be chosen.</summary>
    public double Allowed(double value)
    {
        var low = _details?.EnabledLower ?? Minimum;
        return Math.Min(Math.Max(value, low), Math.Max(low, _details?.EnabledUpper ?? Maximum));
    }

    public void Configure(double lower, double upper, double step, TepWinUISliderDetails? details)
    {
        Minimum = lower;
        Maximum = upper;
        // Without a step, fine enough for any range; the keys move a hundredth and a tenth of it.
        var length = Math.Max(upper - lower, 1e-9);
        StepFrequency = step > 0 ? step : length / 10_000;
        SmallChange = step > 0 ? step : length / 100;
        LargeChange = Math.Max(SmallChange, length / 10);
        if (Same(_details, details)) return;
        _details = details;
        ShowDetails();
    }

    private static bool Same(TepWinUISliderDetails? a, TepWinUISliderDetails? b) =>
        a is null || b is null ? a is null && b is null : a with { Ticks = b.Ticks } == b && a.Ticks.SequenceEqual(b.Ticks);

    protected override void OnApplyTemplate()
    {
        base.OnApplyTemplate();
        _track = GetTemplateChild("HorizontalTemplate") as Grid;
        _line = GetTemplateChild("HorizontalTrackRect") as Rectangle;
        _decrease = GetTemplateChild("HorizontalDecreaseRect") as Rectangle;
        _thumb = GetTemplateChild("HorizontalThumb") as FrameworkElement;
        if (_track is not null) _track.SizeChanged += (_, _) => Place();
        ShowDetails();
    }

    // The slider moves its thumb to the pointer in here, so the change comes after the beginning.
    protected override void OnPointerPressed(PointerRoutedEventArgs e)
    {
        if (IsEnabled) Hold(true);
        base.OnPointerPressed(e);
    }

    protected override void OnPointerReleased(PointerRoutedEventArgs e)
    {
        base.OnPointerReleased(e);
        Hold(false);
    }

    protected override void OnPointerCaptureLost(PointerRoutedEventArgs e)
    {
        base.OnPointerCaptureLost(e);
        Hold(false);
    }

    private void Hold(bool isHeld)
    {
        if (_isHeld == isHeld) return;
        _isHeld = isHeld;
        _held(isHeld);
    }

    private void ShowDetails()
    {
        if (_track is null || _line is null || _decrease is null || _thumb is null) return;
        _thumb.Opacity = _details?.HidesThumb == true ? 0 : 1; // it can still be dragged
        var startsInside = _details?.NeutralValue is not null;
        _decrease.Opacity = startsInside ? 0 : 1;
        if (startsInside && _filled.Parent is null)
        {
            Grid.SetRow(_filled, Grid.GetRow(_line));
            Grid.SetColumnSpan(_filled, 3);
            _filled.Height = _line.Height;
            _filled.SetBinding(Shape.FillProperty, new Binding { Source = _decrease, Path = new PropertyPath("Fill") }); // its colors under the pointer too
            _track.Children.Insert(_track.Children.IndexOf(_thumb), _filled);
        }
        _filled.Visibility = startsInside ? Visibility.Visible : Visibility.Collapsed;

        _marks.Children.Clear();
        _placed.Clear();
        var labelHeight = 0.0;
        foreach (var tick in _details?.Ticks ?? [])
        {
            var mark = new Rectangle { Width = 1, Height = MarkHeight };
            mark.SetBinding(Shape.FillProperty, new Binding { Source = _line, Path = new PropertyPath("Fill") });
            Canvas.SetTop(mark, MarksTop);
            _marks.Children.Add(mark);
            _placed.Add((tick.Value, mark));
            if (string.IsNullOrEmpty(tick.Label)) continue;
            var label = new TextBlock { Text = tick.Label, FontSize = 12 };
            label.SetBinding(TextBlock.ForegroundProperty, new Binding { Source = _line, Path = new PropertyPath("Fill") });
            Canvas.SetTop(label, MarksTop + MarkHeight);
            label.Measure(new Windows.Foundation.Size(double.PositiveInfinity, double.PositiveInfinity));
            labelHeight = Math.Max(labelHeight, label.DesiredSize.Height);
            _marks.Children.Add(label);
            _placed.Add((tick.Value, label));
        }
        if (_marks.Parent is null && _placed.Count > 0)
        {
            Grid.SetRow(_marks, 2);
            Grid.SetColumnSpan(_marks, 3);
            _track.Children.Insert(_track.Children.IndexOf(_thumb), _marks);
        }
        // The room under the track is 14 high in the native template.
        if (_track.RowDefinitions.Count > 2) _track.RowDefinitions[2].Height = new GridLength(labelHeight > 0 ? MarksTop + MarkHeight + labelHeight : 14);
        Place();
    }

    /// <summary>Where the middle of the thumb is at a value. The panel mirrors it from right to left.</summary>
    private double At(double value)
    {
        var thumb = _thumb!.ActualWidth;
        var part = Math.Clamp((value - Minimum) / Math.Max(Maximum - Minimum, 1e-9), 0, 1);
        return thumb / 2 + part * Math.Max(0, _track!.ActualWidth - thumb);
    }

    private void Place()
    {
        if (_track is null || _thumb is null || _track.ActualWidth <= 0) return;
        foreach (var (value, mark) in _placed)
        {
            var width = mark is TextBlock ? mark.DesiredSize.Width : mark.Width;
            Canvas.SetLeft(mark, Math.Clamp(At(value) - width / 2, 0, Math.Max(0, _track.ActualWidth - width)));
        }
        PlaceFilled();
    }

    private void PlaceFilled()
    {
        if (_details?.NeutralValue is not double neutral || _track is null || _thumb is null || _track.ActualWidth <= 0) return;
        double from = At(neutral), to = At(Value);
        _filled.Margin = new Thickness(Math.Min(from, to), 0, 0, 0);
        _filled.Width = Math.Abs(to - from);
    }
}
