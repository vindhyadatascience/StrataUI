using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>
/// Lays out a SwiftUI <c>VStack</c>/<c>HStack</c>. Unlike <see cref="StackPanel"/>, which offers
/// every child unlimited space along the stack axis, it shares leftover space the way SwiftUI
/// does:
/// <list type="bullet">
/// <item>Fixed children (text, buttons, ...) get their natural length.</item>
/// <item>Flexible children (<c>Spacer()</c>, views that take all offered space along the axis
/// such as a TextField in an HStack, or <c>.frame(maxWidth: .infinity)</c>) split what is left
/// equally. <c>Spacer()</c>s come last: beside other flexible children they get what those
/// leave, and at least their <see cref="GetMinLength"/>.</item>
/// <item>A fitting child (one with an <c>.aspectRatio</c>) is offered an equal share too, but
/// takes only its fitted size and comes first: Spacers have what it leaves.</item>
/// <item>A stack with a flexible child takes the whole length it is offered; otherwise it hugs
/// its content. When the offered length is unbounded (e.g. inside a ScrollView) flexible
/// children get their natural (or minimum) length.</item>
/// </list>
/// When the fixed children don't fit, they are offered less, least flexible first (as SwiftUI
/// does), so text wraps or truncates instead of pushing its neighbours out of the stack. A child
/// with <c>.fixedSize()</c> keeps its natural length (<see cref="GetKeepsLength"/>).
/// Across the axis every child gets the stack's full width (VStack) or height (HStack) and
/// positions itself with its own HorizontalAlignment/VerticalAlignment, which the renderer sets
/// from the stack's alignment. A child that fills the axis up to a maximum size also sits at the
/// stack's alignment, where WinUI would center it.
/// In a frame wider than its children need (<see cref="CrossFramePosition"/>), they line up with each
/// other in a box as wide as the widest of them, and the frame's alignment places that box.
/// </summary>
public sealed class TepStackLayoutPanel : Panel
{
    public static readonly DependencyProperty FlexibleProperty = DependencyProperty.RegisterAttached(
        "Flexible", typeof(bool), typeof(TepStackLayoutPanel),
        new PropertyMetadata(false, OnChildLayoutPropertyChanged));

    public static readonly DependencyProperty MinLengthProperty = DependencyProperty.RegisterAttached(
        "MinLength", typeof(double), typeof(TepStackLayoutPanel),
        new PropertyMetadata(0.0, OnChildLayoutPropertyChanged));

    /// <summary>Whether the child shares the stack's leftover space along its axis.</summary>
    // These are set anew after every batch, nearly always to what they are, and writing takes much longer than reading.
    public static bool GetFlexible(UIElement element) => (bool)element.GetValue(FlexibleProperty);
    public static void SetFlexible(UIElement element, bool value) { if (GetFlexible(element) != value) element.SetValue(FlexibleProperty, value); }

    /// <summary>Smallest length a flexible child gets along the axis (<c>Spacer(minLength:)</c>).</summary>
    public static double GetMinLength(UIElement element) => (double)element.GetValue(MinLengthProperty);
    public static void SetMinLength(UIElement element, double value) { if (GetMinLength(element) != value) element.SetValue(MinLengthProperty, value); }

    public static readonly DependencyProperty FitsProperty = DependencyProperty.RegisterAttached(
        "Fits", typeof(bool), typeof(TepStackLayoutPanel),
        new PropertyMetadata(false, OnChildLayoutPropertyChanged));

    public static readonly DependencyProperty IsSpacerProperty = DependencyProperty.RegisterAttached(
        "IsSpacer", typeof(bool), typeof(TepStackLayoutPanel),
        new PropertyMetadata(false, OnChildLayoutPropertyChanged));

    /// <summary>Whether the child's length follows from what it is offered, without taking it all.</summary>
    public static bool GetFits(UIElement element) => (bool)element.GetValue(FitsProperty);
    public static void SetFits(UIElement element, bool value) { if (GetFits(element) != value) element.SetValue(FitsProperty, value); }

    /// <summary>Whether a flexible child is a <c>Spacer</c>, which takes only what fitting children leave.</summary>
    public static bool GetIsSpacer(UIElement element) => (bool)element.GetValue(IsSpacerProperty);
    public static void SetIsSpacer(UIElement element, bool value) { if (GetIsSpacer(element) != value) element.SetValue(IsSpacerProperty, value); }

    public static readonly DependencyProperty MaxLengthProperty = DependencyProperty.RegisterAttached(
        "MaxLength", typeof(double), typeof(TepStackLayoutPanel),
        new PropertyMetadata(double.PositiveInfinity, OnChildLayoutPropertyChanged));

    /// <summary>The most a flexible child takes along the axis, if a view in it has a maximum: Spacers get the rest.</summary>
    public static double GetMaxLength(UIElement element) => (double)element.GetValue(MaxLengthProperty);
    public static void SetMaxLength(UIElement element, double value) { if (GetMaxLength(element) != value) element.SetValue(MaxLengthProperty, value); }

    public static readonly DependencyProperty KeepsLengthProperty = DependencyProperty.RegisterAttached(
        "KeepsLength", typeof(bool), typeof(TepStackLayoutPanel),
        new PropertyMetadata(false, OnChildLayoutPropertyChanged));

    /// <summary>Whether the child is as long as it wants to be even where the stack is too short (<c>.fixedSize()</c>).</summary>
    public static bool GetKeepsLength(UIElement element) => (bool)element.GetValue(KeepsLengthProperty);
    public static void SetKeepsLength(UIElement element, bool value) { if (GetKeepsLength(element) != value) element.SetValue(KeepsLengthProperty, value); }

    private static void OnChildLayoutPropertyChanged(DependencyObject d, DependencyPropertyChangedEventArgs e)
    {
        if (d is FrameworkElement { Parent: TepStackLayoutPanel panel })
        {
            panel.InvalidateMeasure();
        }
    }

    private Orientation _orientation = Orientation.Vertical;
    private double _spacing;
    private double _mainPosition;
    private double _crossPosition = 0.5;
    private double? _crossFramePosition;

    /// <summary>
    /// Where the children sit in a frame longer than they need: 0 at its start, 0.5 in the middle,
    /// 1 at its end. A flexible child leaves no such space.
    /// </summary>
    public double MainPosition
    {
        get => _mainPosition;
        set { if (_mainPosition != value) { _mainPosition = value; InvalidateArrange(); } }
    }

    /// <summary>The stack's alignment across its axis, as a fraction like <see cref="MainPosition"/>.</summary>
    public double CrossPosition
    {
        get => _crossPosition;
        set { if (_crossPosition != value) { _crossPosition = value; InvalidateArrange(); } }
    }

    /// <summary>
    /// Where the box around all children sits across the axis in the stack's frame, as a fraction like
    /// <see cref="MainPosition"/>; null without such a frame.
    /// </summary>
    public double? CrossFramePosition
    {
        get => _crossFramePosition;
        set { if (_crossFramePosition != value) { _crossFramePosition = value; InvalidateArrange(); } }
    }

    public Orientation Orientation
    {
        get => _orientation;
        set { if (_orientation != value) { _orientation = value; InvalidateMeasure(); } }
    }

    public double Spacing
    {
        get => _spacing;
        set { if (_spacing != value) { _spacing = value; InvalidateMeasure(); } }
    }

    // Main-axis length each fixed or fitting child was given in the last measure (less than its desired
    // length when the stack is over-full).
    private readonly Dictionary<UIElement, double> _fixedLengths = new();

    private bool IsVertical => _orientation == Orientation.Vertical;
    private double Main(Size s) => IsVertical ? s.Height : s.Width;
    private double Cross(Size s) => IsVertical ? s.Width : s.Height;
    private Size MakeSize(double main, double cross) => IsVertical ? new Size(cross, main) : new Size(main, cross);

    private List<UIElement> VisibleChildren() =>
        this.ChildrenNow().Where(c => c.Visibility == Visibility.Visible).ToList();

    protected override Size MeasureOverride(Size availableSize)
    {
        var children = VisibleChildren();
        var mainAvailable = Main(availableSize);
        var crossAvailable = Cross(availableSize);
        var spacingTotal = _spacing * Math.Max(0, children.Count - 1);

        double fixedMain = 0, cross = 0;
        var flexible = new List<UIElement>();
        var fitting = new List<UIElement>();
        foreach (var child in children)
        {
            if (GetFlexible(child) || GetFits(child))
            {
                (GetFlexible(child) ? flexible : fitting).Add(child);
                continue;
            }
            child.Measure(MakeSize(double.PositiveInfinity, crossAvailable));
            fixedMain += Main(child.DesiredSize);
            cross = Math.Max(cross, Cross(child.DesiredSize));
        }

        var bounded = !double.IsInfinity(mainAvailable);
        _fixedLengths.Clear();
        foreach (var child in children)
        {
            if (!GetFlexible(child) && !GetFits(child)) _fixedLengths[child] = Main(child.DesiredSize);
        }

        // Over-full: offer the fixed children only what is left after spacing and the flexible
        // children's minimums. Like SwiftUI, settle the least flexible (smallest) first, each
        // offered an equal share of what remains, then re-measure the ones that must shrink.
        var minimums = flexible.Sum(GetMinLength);
        if (bounded && fixedMain > mainAvailable - spacingTotal - minimums)
        {
            var kept = _fixedLengths.Keys.Where(GetKeepsLength).ToList();
            fixedMain = kept.Sum(c => _fixedLengths[c]);
            cross = kept.Select(c => Cross(c.DesiredSize)).DefaultIfEmpty(0).Max();
            var remaining = Math.Max(0, mainAvailable - spacingTotal - minimums - fixedMain);
            var pending = _fixedLengths.Where(kv => !GetKeepsLength(kv.Key)).OrderBy(kv => kv.Value).Select(kv => kv.Key).ToList();
            for (var i = 0; i < pending.Count; i++)
            {
                var child = pending[i];
                var offer = remaining / (pending.Count - i);
                if (_fixedLengths[child] > offer)
                {
                    child.Measure(MakeSize(offer, crossAvailable));
                }
                var length = Math.Min(Main(child.DesiredSize), offer);
                _fixedLengths[child] = length;
                remaining -= length;
                fixedMain += length;
                cross = Math.Max(cross, Cross(child.DesiredSize));
            }
        }

        // Each fitting child is offered as much as every other view that wants more, Spacers aside.
        var filling = flexible.Count(c => !GetIsSpacer(c));
        for (var i = 0; i < fitting.Count; i++)
        {
            var child = fitting[i];
            var offer = Math.Max(0, mainAvailable - fixedMain - spacingTotal - minimums) / (fitting.Count - i + filling);
            child.Measure(MakeSize(offer, crossAvailable));
            var length = Math.Min(Main(child.DesiredSize), offer);
            _fixedLengths[child] = length;
            fixedMain += length;
            cross = Math.Max(cross, Cross(child.DesiredSize));
        }

        double flexibleMain = 0;
        if (bounded)
        {
            flexibleMain = ShareOut(mainAvailable - fixedMain - spacingTotal, flexible,
                (child, offer) => child.Measure(MakeSize(offer, crossAvailable))).Values.Sum();
        }
        foreach (var child in flexible)
        {
            if (!bounded)
            {
                child.Measure(MakeSize(double.PositiveInfinity, crossAvailable));
                flexibleMain += Math.Max(Main(child.DesiredSize), GetMinLength(child));
            }
            cross = Math.Max(cross, Cross(child.DesiredSize));
        }

        var contentMain = fixedMain + flexibleMain + spacingTotal;
        var desiredMain = bounded && flexible.Count > 0 ? Math.Max(mainAvailable, contentMain) : contentMain;
        return MakeSize(desiredMain, cross);
    }

    /// <summary>
    /// Divides the length that fixed children leave. As in SwiftUI, a Spacer has the lowest
    /// priority: the other views share the length first, up to their maximums.
    /// </summary>
    private Dictionary<UIElement, double> ShareOut(double space, List<UIElement> flexible, Action<UIElement, double>? measure = null)
    {
        var lengths = new Dictionary<UIElement, double>();
        var spacers = flexible.Where(GetIsSpacer).ToList();
        var filling = flexible.Where(c => !GetIsSpacer(c)).OrderBy(GetMaxLength).ToList();
        space = Math.Max(0, space - (filling.Count > 0 ? spacers.Sum(GetMinLength) : 0));
        for (var i = 0; i < filling.Count; i++)
        {
            var child = filling[i];
            var offer = space / (filling.Count - i);
            measure?.Invoke(child, offer);
            // What is in the child beside the view with a maximum can still be longer than that.
            var length = spacers.Count == 0 ? offer : Math.Min(offer, Math.Max(GetMaxLength(child), Main(child.DesiredSize)));
            lengths[child] = length;
            space -= length;
        }
        foreach (var spacer in spacers)
        {
            var share = space / spacers.Count;
            lengths[spacer] = filling.Count > 0 ? GetMinLength(spacer) + share : Math.Max(share, GetMinLength(spacer));
            measure?.Invoke(spacer, lengths[spacer]);
        }
        return lengths;
    }

    protected override Size ArrangeOverride(Size finalSize)
    {
        var children = VisibleChildren();
        var finalMain = Main(finalSize);
        var finalCross = Cross(finalSize);
        var spacingTotal = _spacing * Math.Max(0, children.Count - 1);

        double fixedMain = 0;
        var flexible = new List<UIElement>();
        foreach (var child in children)
        {
            if (GetFlexible(child)) flexible.Add(child);
            else fixedMain += FixedLength(child);
        }
        var shares = ShareOut(finalMain - fixedMain - spacingTotal, flexible);

        var position = flexible.Count > 0 ? 0 : Math.Max(0, finalMain - fixedMain - spacingTotal) * MainPosition;
        var box = finalCross;
        if (_crossFramePosition is not null && children.Count > 0)
            box = Math.Min(finalCross, children.Max(c => FillsCross(c) ? MaxCross(c) : Cross(c.DesiredSize)));
        var boxStart = (finalCross - box) * (_crossFramePosition ?? 0);
        foreach (var child in children)
        {
            var length = shares.TryGetValue(child, out var share) ? share : FixedLength(child);
            var cross = Math.Min(box, MaxCross(child));
            var crossStart = boxStart + (box - cross) * CrossPosition;
            child.Arrange(IsVertical
                ? new Rect(crossStart, position, cross, length)
                : new Rect(position, crossStart, length, cross));
            position += length + _spacing;
        }
        return finalSize;
    }

    private bool FillsCross(UIElement child) => child is FrameworkElement e &&
        (IsVertical ? e.HorizontalAlignment == HorizontalAlignment.Stretch : e.VerticalAlignment == VerticalAlignment.Stretch);

    /// <summary>The most a child that fills the cross axis takes of it, its margin included.</summary>
    private double MaxCross(UIElement child) => child switch
    {
        FrameworkElement { HorizontalAlignment: HorizontalAlignment.Stretch } e when IsVertical => e.MaxWidth + e.Margin.Left + e.Margin.Right,
        FrameworkElement { VerticalAlignment: VerticalAlignment.Stretch } e when !IsVertical => e.MaxHeight + e.Margin.Top + e.Margin.Bottom,
        _ => double.PositiveInfinity,
    };

    private double FixedLength(UIElement child) =>
        _fixedLengths.TryGetValue(child, out var length) ? length : Main(child.DesiredSize);
}
