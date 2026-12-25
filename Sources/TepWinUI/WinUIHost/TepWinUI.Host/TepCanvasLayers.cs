using System.Collections.Immutable;
using System.Numerics;
using System.Text.Json;
using Microsoft.UI.Composition;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Hosting;
using Microsoft.UI.Xaml.Media;
using Windows.Foundation;
using Windows.Graphics.Effects;
using Color = Windows.UI.Color;

namespace TepWinUI.Host;

/// <summary>What is made of a picture. The compositor wants a source of its own for each use of it.</summary>
internal delegate IGraphicsEffectSource TepCanvasEffect(Func<IGraphicsEffectSource> picture);

/// <summary>A picture of its own in a canvas. First come the effects, then the opacity, then the blend mode.</summary>
internal sealed record TepCanvasLayer(double Opacity, string? BlendMode, IReadOnlyList<TepCanvasEffect> Effects, double Margin)
{
    /// <summary><paramref name="nextColor"/> gives the colors of the effects in their order.</summary>
    public static TepCanvasLayer From(JsonElement layer, Func<Color> nextColor)
    {
        var effects = new List<TepCanvasEffect>();
        var margin = 0.0;
        if (layer.TryGetProperty("effects", out var all) && all.ValueKind == JsonValueKind.Array)
        {
            foreach (var effect in all.EnumerateArray())
            {
                if (effect.TryGetProperty("matrix", out var matrix))
                {
                    var rows = matrix.GetProperty("_0").EnumerateArray().Select(n => n.GetDouble()).ToArray();
                    if (rows.Length == 20) effects.Add(picture => D2DEffect.Matrix(rows, picture()));
                }
                else if (effect.TryGetProperty("blur", out var blur))
                {
                    var radius = Number(blur, "radius");
                    margin += 3 * radius;
                    if (radius >= 0.01) effects.Add(picture => D2DEffect.Blur(radius, picture()));
                }
                else if (effect.TryGetProperty("threshold", out var threshold))
                {
                    var (min, max, color) = (Number(threshold, "min"), Number(threshold, "max", 1), nextColor());
                    effects.Add(picture => Threshold(picture, min, max, color));
                }
                else if (effect.TryGetProperty("shadow", out var shadow))
                {
                    shadow = shadow.GetProperty("_0");
                    var (radius, x, y, color) = (Number(shadow, "radius"), Number(shadow, "x"), Number(shadow, "y"), nextColor());
                    var (isAbove, isAlone, isInverse) = (Is(shadow, "isAbove"), Is(shadow, "isAlone"), Is(shadow, "isInverse"));
                    margin += 3 * radius + Math.Max(Math.Abs(x), Math.Abs(y));
                    effects.Add(picture =>
                    {
                        var cast = D2DEffect.Blur(radius, picture());
                        if (x != 0 || y != 0) cast = D2DEffect.Offset(x, y, cast);
                        cast = Tinted(cast, color, isInverse ? -1 : 1, isInverse ? 1 : 0);
                        return isAlone ? cast : isAbove ? D2DEffect.Composite(0, picture(), cast) : D2DEffect.Composite(0, cast, picture());
                    });
                }
            }
        }
        var mode = layer.TryGetProperty("blendMode", out var name) && name.ValueKind == JsonValueKind.String ? name.GetString() : null;
        return new(Math.Clamp(Number(layer, "opacity", 1), 0, 1), mode, effects, margin);
    }

    /// <summary>All in one color, with as much of its opacity as the picture has there.</summary>
    private static IGraphicsEffectSource Tinted(IGraphicsEffectSource source, Color color, double part, double added)
    {
        var opacity = color.A / 255.0;
        return D2DEffect.Matrix([0, 0, 0, 0, color.R / 255.0, 0, 0, 0, 0, color.G / 255.0, 0, 0, 0, 0, color.B / 255.0, 0, 0, 0, part * opacity, added * opacity], source);
    }

    private static IGraphicsEffectSource Threshold(Func<IGraphicsEffectSource> picture, double min, double max, Color color)
    {
        // From nothing to all within one step of 255.
        const double steep = 255;
        IGraphicsEffectSource Step(double part, double added) =>
            D2DEffect.Matrix([0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, part, added], picture());
        var kept = Step(steep, 0.5 - steep * min);
        if (max < 1) kept = D2DEffect.Composite(3, kept, Step(-steep, steep * max + 0.5));
        return Tinted(kept, color, 1, 0);
    }

    /// <summary>What is seen of the layer on what is below it.</summary>
    public IGraphicsEffectSource On(IGraphicsEffectSource below, IGraphicsEffectSource above)
    {
        uint? composite = BlendMode switch
        {
            "destinationOver" => 1, "sourceIn" => 2, "destinationIn" => 3, "sourceOut" => 4, "destinationOut" or "clear" => 5,
            "sourceAtop" => 6, "destinationAtop" => 7, "xor" => 8, "plusLighter" => 9, "copy" => 10, _ => null,
        };
        if (composite is { } mode) return D2DEffect.Composite(mode, below, above);
        uint? blend = BlendMode switch
        {
            "multiply" => 0, "screen" => 1, "darken" or "plusDarker" => 2, "lighten" => 3, "colorBurn" => 5, "colorDodge" => 9, "overlay" => 11,
            "softLight" => 12, "hardLight" => 13, "difference" => 18, "exclusion" => 19, "hue" => 20, "saturation" => 21, "color" => 22,
            "luminosity" => 23, _ => null,
        };
        return blend is { } kind ? D2DEffect.Blend(kind, below, above) : D2DEffect.Composite(0, below, above);
    }

    private static double Number(JsonElement element, string name, double fallback = 0) =>
        element.TryGetProperty(name, out var number) && number.ValueKind == JsonValueKind.Number ? number.GetDouble() : fallback;

    private static bool Is(JsonElement element, string name) => element.TryGetProperty(name, out var value) && value.ValueKind == JsonValueKind.True;
}

/// <summary>A move, or a clip to a frame or a path.</summary>
internal sealed class TepCanvasStep
{
    public Matrix Matrix { get; } = Matrix.Identity;
    public Rect? Frame { get; }
    public PathGeometry? Path { get; }
    public bool IsInverse { get; }

    public TepCanvasStep(Matrix matrix) => Matrix = matrix;
    public TepCanvasStep(Rect frame) => Frame = frame;
    public TepCanvasStep(PathGeometry path, bool isInverse) => (Path, IsInverse) = (path, isInverse);
}

/// <summary>
/// Where the next command of a canvas is drawn. Moves and clips to a frame are canvases inside one another.
/// What a layer or a clip to a path makes one picture is drawn out of sight, and shown through an effect.
/// </summary>
internal sealed class TepCanvasLayers
{
    /// <summary>A layer. Its root has the coordinates of the whole canvas.</summary>
    private sealed class Scope(Canvas root, TepCanvasLayer? layer, ImmutableList<TepCanvasStep> steps)
    {
        public Canvas Root = root;
        public readonly TepCanvasLayer? Layer = layer;
        public ImmutableList<TepCanvasStep> Steps = steps;
        public Canvas Current = root;
        /// <summary>What is drawn now is clipped to paths, all of it as one picture.</summary>
        public Canvas? Clipped;
        public readonly Stack<(ImmutableList<TepCanvasStep> Steps, Canvas Current, Canvas Base)> Saved = new();
        public Canvas Base => Clipped ?? Root;
    }

    private readonly Canvas _canvas;
    private readonly TepCanvasPictures? _pictures;
    private readonly double _margin;
    private readonly Stack<Scope> _scopes = new();

    public TepCanvasLayers(Canvas canvas, TepCanvasPictures? pictures, double margin)
    {
        (_canvas, _pictures, _margin) = (canvas, pictures, margin);
        _scopes.Push(new(canvas, null, []));
    }

    public Canvas Current => _scopes.Peek().Current;

    public void Save()
    {
        var scope = _scopes.Peek();
        scope.Saved.Push((scope.Steps, scope.Current, scope.Base));
    }

    public void Restore()
    {
        var scope = _scopes.Peek();
        if (!scope.Saved.TryPop(out var before)) return;
        var isSameClip = Paths(before.Steps).SequenceEqual(Paths(scope.Steps));
        if (!isSameClip) ShowClipped(scope);
        scope.Steps = before.Steps;
        if (isSameClip && before.Base == scope.Base || !isSameClip && !Paths(before.Steps).Any() && before.Base == scope.Root) scope.Current = before.Current;
        else Continue(scope);
    }

    public void Enter(TepCanvasStep step)
    {
        var scope = _scopes.Peek();
        if (step.Path is not null) ShowClipped(scope);
        scope.Steps = scope.Steps.Add(step);
        if (step.Path is not null) Continue(scope);
        else scope.Current = Inside(scope.Current, step);
    }

    public void Begin(TepCanvasLayer layer)
    {
        // The clips around a layer are for what its effects make of it.
        var moves = _scopes.Peek().Steps.RemoveAll(s => s.Frame is not null || s.Path is not null);
        var scope = new Scope(new Canvas(), layer, moves);
        Continue(scope);
        _scopes.Push(scope);
    }

    public void End()
    {
        if (_scopes.Count < 2) return;
        var scope = _scopes.Pop();
        ShowClipped(scope);
        var (layer, outer) = (scope.Layer!, _scopes.Peek());
        // One after the other: there is a limit to what fits in one effect of the compositor.
        var picture = scope.Root;
        foreach (var effect in layer.Effects)
        {
            var changed = new Canvas();
            Show(changed, [picture], part => effect(() => part(0)));
            picture = changed;
        }
        if (layer.BlendMode is null)
        {
            if (Placed(outer.Current, outer.Steps) is not { } place) return;
            // The opacity of an element is that of each thing in it, which then show through one another.
            if (layer.Opacity < 1) Show(place, [picture], part => WithOpacity(part(0), layer.Opacity));
            else place.Children.Add(picture);
            return;
        }

        // It is mixed with all that the outer layer has so far, and that goes on from there.
        ShowClipped(outer);
        if (outer.Steps.Any(s => s.Frame is not null || s.Path is not null))
        {
            var clipped = new Canvas();
            if (Placed(Following(clipped, outer.Steps), outer.Steps) is { } place) place.Children.Add(picture);
            picture = new Canvas();
            ShowInPaths(picture, clipped, outer.Steps);
        }
        var below = new Canvas();
        while (outer.Root.Children.Count > 0)
        {
            var child = outer.Root.Children[0];
            outer.Root.Children.RemoveAt(0);
            below.Children.Add(child);
        }
        Show(outer.Root, [below, picture], part => layer.On(part(0), WithOpacity(part(1), layer.Opacity)));
        Continue(outer);
    }

    public void Finish()
    {
        while (_scopes.Count > 1) End();
        ShowClipped(_scopes.Peek());
    }

    private static IEnumerable<TepCanvasStep> Paths(IEnumerable<TepCanvasStep> steps) => steps.Where(s => s.Path is not null);

    private static IGraphicsEffectSource WithOpacity(IGraphicsEffectSource source, double opacity) => opacity == 1 ? source :
        D2DEffect.Matrix([1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, opacity, 0], source);

    /// <summary>Starts anew at the steps of the layer.</summary>
    private static void Continue(Scope scope)
    {
        if (scope.Clipped is null && Paths(scope.Steps).Any()) scope.Clipped = new Canvas();
        scope.Current = Following(scope.Base, scope.Steps);
    }

    private static Canvas Following(Canvas from, IEnumerable<TepCanvasStep> steps) => steps.Aggregate(from, Inside);

    private static Canvas Inside(Canvas outer, TepCanvasStep step)
    {
        if (step.Path is not null) return outer; // for all of it, later
        var inner = step.Frame is { } frame
            ? new Canvas { Clip = new RectangleGeometry { Rect = frame } } : new Canvas { RenderTransform = new MatrixTransform { Matrix = step.Matrix } };
        outer.Children.Add(inner);
        return inner;
    }

    /// <summary>A place with the coordinates of the whole canvas inside one that was moved. There is none if that has no area.</summary>
    private static Canvas? Placed(Canvas current, IEnumerable<TepCanvasStep> steps)
    {
        var all = steps.Aggregate(Matrix3x2.Identity, (outer, s) =>
            new Matrix3x2((float)s.Matrix.M11, (float)s.Matrix.M12, (float)s.Matrix.M21, (float)s.Matrix.M22, (float)s.Matrix.OffsetX, (float)s.Matrix.OffsetY) * outer);
        if (all.IsIdentity) return current;
        if (!Matrix3x2.Invert(all, out var back)) return null;
        var place = new Canvas { RenderTransform = new MatrixTransform { Matrix = new Matrix(back.M11, back.M12, back.M21, back.M22, back.M31, back.M32) } };
        current.Children.Add(place);
        return place;
    }

    private void ShowClipped(Scope scope)
    {
        if (scope.Clipped is not { } clipped) return;
        scope.Clipped = null;
        ShowInPaths(scope.Root, clipped, scope.Steps);
    }

    /// <summary>Shows what the paths among the steps leave of a picture, each path where the steps before it put it.</summary>
    private void ShowInPaths(Canvas place, Canvas picture, ImmutableList<TepCanvasStep> steps)
    {
        var paths = steps.Select((step, index) => (step, index)).Where(s => s.step.Path is not null).ToList();
        if (paths.Count == 0)
        {
            place.Children.Add(picture);
            return;
        }
        var masks = paths.Select(p =>
        {
            var mask = new Canvas();
            Following(mask, steps.Take(p.index).Where(s => s.Frame is null)).Children.Add(new Microsoft.UI.Xaml.Shapes.Path
            {
                Data = Copy(p.step.Path!), Fill = new SolidColorBrush(Microsoft.UI.Colors.Black),
            });
            return mask;
        });
        Show(place, [picture, .. masks], part => paths.Select((p, i) => (p.step.IsInverse, Mask: part(i + 1)))
            .Aggregate(part(0), (left, p) => D2DEffect.Composite(p.IsInverse ? 5u : 3u, left, p.Mask)));
    }

    /// <summary>A geometry can only be in one place.</summary>
    private static PathGeometry Copy(PathGeometry geometry)
    {
        var copy = new PathGeometry { FillRule = geometry.FillRule };
        foreach (var figure in geometry.Figures)
        {
            var other = new PathFigure { StartPoint = figure.StartPoint, IsClosed = figure.IsClosed };
            foreach (var segment in figure.Segments)
            {
                other.Segments.Add(segment switch
                {
                    LineSegment s => new LineSegment { Point = s.Point },
                    QuadraticBezierSegment s => new QuadraticBezierSegment { Point1 = s.Point1, Point2 = s.Point2 },
                    BezierSegment s => new BezierSegment { Point1 = s.Point1, Point2 = s.Point2, Point3 = s.Point3 },
                    ArcSegment s => new ArcSegment { Point = s.Point, Size = s.Size, SweepDirection = s.SweepDirection, IsLargeArc = s.IsLargeArc, RotationAngle = s.RotationAngle },
                    _ => throw new InvalidOperationException("a segment that no canvas has"),
                });
            }
            copy.Figures.Add(other);
        }
        return copy;
    }

    private void Show(Canvas place, Canvas[] parts, Func<Func<int, IGraphicsEffectSource>, IGraphicsEffectSource> effect) =>
        _pictures!.Show(place, parts, effect, _margin);
}

/// <summary>The pictures of one canvas that are shown through effects. They are as large as it is.</summary>
internal sealed class TepCanvasPictures
{
    private readonly Canvas _canvas;
    private readonly List<Action<Vector2>> _sized = [];

    public TepCanvasPictures(Canvas canvas)
    {
        _canvas = canvas;
        canvas.SizeChanged += (_, _) => _sized.ForEach(s => s(Size));
    }

    private Vector2 Size => new((float)_canvas.ActualWidth, (float)_canvas.ActualHeight);

    public void Forget() => _sized.Clear();

    /// <summary>Shows what an effect makes of the parts, which aren't seen themselves.</summary>
    public void Show(Canvas place, Canvas[] parts, Func<Func<int, IGraphicsEffectSource>, IGraphicsEffectSource> effect, double margin)
    {
        var compositor = ElementCompositionPreview.GetElementVisual(_canvas).Compositor;
        var around = new Vector2((float)margin);
        var uses = new List<int>();
        var made = effect(part =>
        {
            uses.Add(part);
            return new CompositionEffectSourceParameter($"use{uses.Count - 1}");
        });
        var brush = compositor.CreateEffectFactory((IGraphicsEffect)made).CreateBrush();

        // Only what is in the window is drawn, so they are, but behind nothing: their group has no opacity.
        var hidden = new Canvas();
        ElementCompositionPreview.GetElementVisual(hidden).Opacity = 0;
        place.Children.Add(hidden);
        var sprite = compositor.CreateSpriteVisual();
        sprite.Offset = new Vector3(-around, 0);
        sprite.Brush = brush;
        var surfaces = new List<CompositionVisualSurface>();
        foreach (var (part, index) in parts.Select((p, i) => (p, i)))
        {
            hidden.Children.Add(part);
            var surface = compositor.CreateVisualSurface();
            surface.SourceVisual = ElementCompositionPreview.GetElementVisual(part);
            surface.SourceOffset = -around;
            surfaces.Add(surface);
            for (var use = 0; use < uses.Count; use++)
            {
                if (uses[use] == index) brush.SetSourceParameter($"use{use}", compositor.CreateSurfaceBrush(surface));
            }
        }
        void Fit(Vector2 size)
        {
            sprite.Size = size + 2 * around;
            surfaces.ForEach(s => s.SourceSize = size + 2 * around);
        }
        Fit(Size);
        _sized.Add(Fit);
        var shown = new Canvas();
        place.Children.Add(shown);
        ElementCompositionPreview.SetElementChildVisual(shown, sprite);
    }
}
