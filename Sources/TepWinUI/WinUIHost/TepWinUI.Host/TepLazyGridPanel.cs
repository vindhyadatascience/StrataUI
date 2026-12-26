using System.Globalization;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>
/// Lays out a SwiftUI <c>LazyVGrid</c> (or, with <see cref="Orientation"/> horizontal, a
/// <c>LazyHGrid</c>). The tracks are its <c>GridItem</c>s, sized as SwiftUI does along the
/// cross axis (width for a LazyVGrid):
/// <list type="bullet">
/// <item><c>.fixed(n)</c>: exactly n.</item>
/// <item><c>.adaptive(minimum:maximum:)</c>: as many tracks as fit at the minimum size, sharing the
/// track's space equally (up to the maximum).</item>
/// <item><c>.flexible(minimum:maximum:)</c>: an equal share of what the fixed and adaptive tracks
/// leave, clamped to its bounds.</item>
/// </list>
/// Cells flow across the tracks, then on to the next line; each line is as long as its longest
/// cell. A cell sits in its slot at its track's <c>GridItem</c> alignment ("…@leading,top"), else
/// with its own alignment (default center).
/// </summary>
public sealed class TepLazyGridPanel : Panel
{
    private Orientation _orientation = Orientation.Vertical;
    private double _spacing = 8;
    private IReadOnlyList<string> _specs = new[] { "flexible:10:inf" };

    /// <summary>Vertical: a LazyVGrid (tracks are columns). Horizontal: a LazyHGrid (tracks are rows).</summary>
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

    /// <summary>One spec per GridItem: "fixed:80", "flexible:10:inf", "adaptive:80:inf".</summary>
    public IReadOnlyList<string> Specs
    {
        get => _specs;
        set
        {
            var next = value is { Count: > 0 } ? value : new[] { "flexible:10:inf" };
            if (!next.SequenceEqual(_specs)) { _specs = next; InvalidateMeasure(); }
        }
    }

    private bool IsVertical => _orientation == Orientation.Vertical;
    private double Track(Size s) => IsVertical ? s.Width : s.Height; // across the tracks
    private double Line(Size s) => IsVertical ? s.Height : s.Width;  // along the flow
    private Size MakeSize(double track, double line) => IsVertical ? new Size(track, line) : new Size(line, track);

    private double[] _tracks = Array.Empty<double>();
    private (string? horizontal, string? vertical)[] _trackAlignments = Array.Empty<(string?, string?)>();
    private readonly List<double> _lines = new();

    private enum Kind { Fixed, Flexible, Adaptive }

    private static (string? horizontal, string? vertical) ParseAlignment(string spec)
    {
        var at = spec.IndexOf('@');
        if (at < 0) return (null, null);
        var parts = spec[(at + 1)..].Split(',');
        return (parts[0], parts.Length > 1 ? parts[1] : null);
    }

    private static (Kind kind, double min, double max) Parse(string spec)
    {
        var at = spec.IndexOf('@');
        var parts = (at < 0 ? spec : spec[..at]).Split(':');
        static double Num(string s) =>
            s == "inf" ? double.PositiveInfinity : double.Parse(s, CultureInfo.InvariantCulture);
        return parts[0] switch
        {
            "fixed" => (Kind.Fixed, Num(parts[1]), Num(parts[1])),
            "adaptive" => (Kind.Adaptive, Num(parts[1]), parts.Length > 2 ? Num(parts[2]) : double.PositiveInfinity),
            _ => (Kind.Flexible, parts.Length > 1 ? Num(parts[1]) : 10, parts.Length > 2 ? Num(parts[2]) : double.PositiveInfinity),
        };
    }

    /// <summary>Resolves every track's size for the available length across the tracks.</summary>
    private double[] ResolveTracks(double available, IReadOnlyList<UIElement> children)
    {
        var specs = _specs.Select(Parse).ToList();
        if (double.IsInfinity(available))
        {
            // Unbounded (e.g. a LazyVGrid in a horizontal ScrollView): size to the widest cell.
            var natural = 0.0;
            foreach (var c in children)
            {
                c.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
                natural = Math.Max(natural, Track(c.DesiredSize));
            }
            return specs.Select(s => s.kind == Kind.Fixed ? s.min : Math.Clamp(natural, s.min, Math.Max(s.min, s.max))).ToArray();
        }

        var tracks = new List<double>();
        var spacingTotal = _spacing * Math.Max(0, specs.Count - 1);
        var remaining = available - spacingTotal;
        var flexibleCount = 0;
        foreach (var s in specs)
        {
            if (s.kind == Kind.Fixed) remaining -= s.min;
            else if (s.kind == Kind.Flexible) flexibleCount++;
        }
        var adaptiveCount = specs.Count(s => s.kind == Kind.Adaptive);
        // Fixed tracks take their size; adaptive and flexible items share the rest equally.
        var share = Math.Max(0, remaining) / Math.Max(1, flexibleCount + adaptiveCount);
        foreach (var s in specs)
        {
            switch (s.kind)
            {
                case Kind.Fixed:
                    tracks.Add(s.min);
                    break;
                case Kind.Flexible:
                    tracks.Add(Math.Clamp(share, s.min, Math.Max(s.min, s.max)));
                    break;
                case Kind.Adaptive:
                    // As many minimum-size tracks as fit in this item's share, then grow them evenly.
                    var count = Math.Max(1, (int)Math.Floor((share + _spacing) / (s.min + _spacing)));
                    var size = (share - _spacing * (count - 1)) / count;
                    size = Math.Clamp(size, s.min, Math.Max(s.min, s.max));
                    for (var i = 0; i < count; i++) tracks.Add(size);
                    break;
            }
        }
        return tracks.ToArray();
    }

    /// <summary>Each resolved track's alignment (an adaptive item's tracks share its own).</summary>
    private (string?, string?)[] ResolveTrackAlignments()
    {
        if (_tracks.Length == _specs.Count) return _specs.Select(ParseAlignment).ToArray();
        // An adaptive item expanded into several tracks: they all take its alignment.
        var adaptive = _specs.FirstOrDefault(s => s.StartsWith("adaptive", StringComparison.Ordinal));
        return Enumerable.Repeat(adaptive is null ? ((string?)null, (string?)null) : ParseAlignment(adaptive), _tracks.Length).ToArray();
    }

    protected override Size MeasureOverride(Size availableSize)
    {
        var children = this.ChildrenNow().Where(c => c.Visibility == Visibility.Visible).ToList();
        _tracks = ResolveTracks(Track(availableSize), children);
        _trackAlignments = ResolveTrackAlignments();
        _lines.Clear();

        var perLine = Math.Max(1, _tracks.Length);
        for (var start = 0; start < children.Count; start += perLine)
        {
            var line = 0.0;
            for (var i = 0; i < perLine && start + i < children.Count; i++)
            {
                var child = children[start + i];
                child.Measure(MakeSize(_tracks[i], double.PositiveInfinity));
                line = Math.Max(line, Line(child.DesiredSize));
            }
            _lines.Add(line);
        }

        var trackTotal = _tracks.Sum() + _spacing * Math.Max(0, _tracks.Length - 1);
        var lineTotal = _lines.Sum() + _spacing * Math.Max(0, _lines.Count - 1);
        // A grid with flexible or adaptive tracks takes the whole length it is offered across them.
        var across = !double.IsInfinity(Track(availableSize)) && _specs.Any(s => !s.StartsWith("fixed", StringComparison.Ordinal))
            ? Math.Max(Track(availableSize), trackTotal)
            : trackTotal;
        return MakeSize(across, lineTotal);
    }

    protected override Size ArrangeOverride(Size finalSize)
    {
        var children = this.ChildrenNow().Where(c => c.Visibility == Visibility.Visible).ToList();
        if (_tracks.Length == 0) return finalSize;

        // Center the tracks when they don't fill the grid (e.g. all fixed), as SwiftUI does.
        var trackTotal = _tracks.Sum() + _spacing * Math.Max(0, _tracks.Length - 1);
        var offset = Math.Max(0, (Track(finalSize) - trackTotal) / 2);

        var perLine = _tracks.Length;
        double linePos = 0;
        for (var l = 0; l * perLine < children.Count; l++)
        {
            var lineLength = l < _lines.Count ? _lines[l] : 0;
            double trackPos = offset;
            for (var i = 0; i < perLine && l * perLine + i < children.Count; i++)
            {
                var child = children[l * perLine + i];
                var slot = IsVertical
                    ? new Rect(trackPos, linePos, _tracks[i], lineLength)
                    : new Rect(linePos, trackPos, lineLength, _tracks[i]);
                child.Arrange(i < _trackAlignments.Length ? Place(child, slot, _trackAlignments[i]) : slot);
                trackPos += _tracks[i] + _spacing;
            }
            linePos += lineLength + _spacing;
        }
        return finalSize;
    }

    /// <summary>
    /// The part of its slot a cell takes at its track's alignment: its own size there, unless it
    /// stretches (a view that takes all offered space fills the slot, as in SwiftUI).
    /// </summary>
    private static Rect Place(UIElement child, Rect slot, (string? horizontal, string? vertical) alignment)
    {
        var fe = child as FrameworkElement;
        var x = slot.X;
        var width = slot.Width;
        if (alignment.horizontal is { } h && fe?.HorizontalAlignment != HorizontalAlignment.Stretch)
        {
            width = Math.Min(child.DesiredSize.Width, slot.Width);
            x += h switch { "leading" => 0, "trailing" => slot.Width - width, _ => (slot.Width - width) / 2 };
        }
        var y = slot.Y;
        var height = slot.Height;
        if (alignment.vertical is { } v && fe?.VerticalAlignment != VerticalAlignment.Stretch)
        {
            height = Math.Min(child.DesiredSize.Height, slot.Height);
            y += v switch { "top" => 0, "bottom" => slot.Height - height, _ => (slot.Height - height) / 2 };
        }
        return new Rect(x, y, width, height);
    }
}
