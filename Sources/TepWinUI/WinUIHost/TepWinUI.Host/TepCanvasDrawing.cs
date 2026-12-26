using System.Text.Json;
using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Media.Imaging;
using Windows.Foundation;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    /// <summary>
    /// Draws a Canvas's commands as elements. A move or clip puts what follows on a layer of its
    /// own, inside the one before it, and restoring goes back to the layer that was saved.
    /// <paramref name="isShape"/>: it is a shape that no native box looks like.
    /// <paramref name="colorSpecs"/> are the commands' colors in the order they are used.
    /// </summary>
    private static void RenderWinUICanvas(Canvas canvas, string? commandsJson, IReadOnlyList<string>? colorSpecs, bool isShape)
    {
        // Nothing is drawn outside of a Canvas, but the shadow or outline of a shape is. The clip follows its size.
        var visual = Microsoft.UI.Xaml.Hosting.ElementCompositionPreview.GetElementVisual(canvas);
        if (isShape != visual.Clip is null) visual.Clip = isShape ? null : visual.Compositor.CreateInsetClip();
        canvas.Children.Clear();
        CanvasRest? rest = null;
        if (_canvasRests.TryGetValue(canvas, out var before)) before.Timer.Stop();
        CanvasPictures.TryGetValue(canvas, out var pictures);
        pictures?.Forget();
        if (string.IsNullOrWhiteSpace(commandsJson)) return;
        using var doc = JsonDocument.Parse(commandsJson);
        if (doc.RootElement.ValueKind != JsonValueKind.Array) return;

        var colors = new Queue<string>(colorSpecs ?? Array.Empty<string>());
        string? NextColor() => colors.TryDequeue(out var spec) ? spec : null;
        Brush NextBrush() => BrushFrom(NextColor() ?? "theme:TextFillColorPrimaryBrush") ?? new SolidColorBrush(Microsoft.UI.Colors.Black);

        if (HasPictures(doc.RootElement)) pictures ??= CanvasPictures.GetValue(canvas, c => new TepCanvasPictures(c));
        var drawing = new TepCanvasLayers(canvas, pictures, Margin(doc.RootElement));
        void Move(Matrix matrix) => drawing.Enter(new(matrix));

        foreach (var command in doc.RootElement.EnumerateArray())
        {
            var property = command.EnumerateObject().FirstOrDefault();
            var value = property.Value;
            var layer = drawing.Current;
            switch (property.Name)
            {
                case "save":
                    drawing.Save();
                    break;
                case "restore":
                    drawing.Restore();
                    break;
                case "layer":
                    drawing.Begin(TepCanvasLayer.From(value.GetProperty("_0"), () => TryParseColor(NextColor(), out var c) ? c : Microsoft.UI.Colors.Transparent));
                    break;
                case "endLayer":
                    drawing.End();
                    break;
                case "clipPath":
                    if (TepCanvasGeometry.From(value.GetProperty("path")) is not { } clipPath) clipPath = new PathGeometry();
                    if (value.TryGetProperty("eoFill", out var isEvenOdd) && isEvenOdd.ValueKind == JsonValueKind.True) clipPath.FillRule = FillRule.EvenOdd;
                    drawing.Enter(new(clipPath, value.TryGetProperty("isInverse", out var isInverse) && isInverse.ValueKind == JsonValueKind.True));
                    break;
                case "translate":
                    Move(new Matrix(1, 0, 0, 1, Number(value, "x"), Number(value, "y")));
                    break;
                case "scale":
                    Move(new Matrix(Number(value, "x"), 0, 0, Number(value, "y"), 0, 0));
                    break;
                case "rotate":
                    var (sin, cos) = Math.SinCos(Number(value, "radians"));
                    Move(new Matrix(cos, sin, -sin, cos, 0, 0));
                    break;
                case "clip":
                    drawing.Enter(new(TepCanvasGeometry.RectIn(value, "rect")));
                    break;
                case "fill":
                    AddPath(layer, value, fill: NextBrush());
                    break;
                case "stroke":
                    AddPath(layer, value, stroke: NextBrush());
                    break;
                case "fillLinearGradient":
                {
                    var gradient = new LinearGradientBrush
                    {
                        MappingMode = BrushMappingMode.Absolute,
                        StartPoint = TepCanvasGeometry.PointIn(value, "start"),
                        EndPoint = TepCanvasGeometry.PointIn(value, "end"),
                    };
                    foreach (var stop in Stops(value, NextColor)) gradient.GradientStops.Add(stop);
                    AddPath(layer, value, fill: gradient);
                    break;
                }
                case "fillRadialGradient":
                {
                    var (start, end) = (Number(value, "startRadius"), Math.Max(Number(value, "endRadius"), 0.001));
                    var center = TepCanvasGeometry.PointIn(value, "center");
                    var gradient = new RadialGradientBrush
                    {
                        MappingMode = BrushMappingMode.Absolute,
                        Center = center,
                        GradientOrigin = center,
                        RadiusX = end,
                        RadiusY = end,
                    };
                    foreach (var stop in Stops(value, NextColor))
                    {
                        stop.Offset = (start + stop.Offset * (end - start)) / end;
                        gradient.GradientStops.Add(stop);
                    }
                    AddPath(layer, value, fill: gradient);
                    break;
                }
                case "paint":
                {
                    var stops = Stops(value.GetProperty("paint"), NextColor).ToList();
                    var stroke = value.TryGetProperty("stroke", out var outline) && outline.ValueKind == JsonValueKind.Object ? outline : (JsonElement?)null;
                    var evenOdd = value.TryGetProperty("eoFill", out var eo) && eo.ValueKind == JsonValueKind.True;
                    AddPaintedPath(layer, value, stops, stroke, evenOdd);
                    break;
                }
                case "drawText":
                {
                    var text = new TextBlock
                    {
                        Text = value.TryGetProperty("text", out var t) ? t.GetString() ?? string.Empty : string.Empty,
                        FontSize = Math.Max(Number(value, "fontSize", 14), 0.1),
                        Foreground = NextBrush(),
                        UseLayoutRounding = false, // as it is measured
                    };
                    if (value.TryGetProperty("isBold", out var bold) && bold.ValueKind == JsonValueKind.True) text.FontWeight = FontWeights.SemiBold;
                    text.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
                    Place(layer, text, value, text.DesiredSize);
                    KeepAnchored(layer, text, value); // it can measure differently in the window
                    break;
                }
                case "styledText":
                {
                    var text = TepCanvasText.Block(value.GetProperty("_0"), NextBrush);
                    var at = TepCanvasGeometry.PointIn(value, "at");
                    var anchor = TepCanvasGeometry.PointIn(value, "anchor");
                    if (anchor != new Point())
                    {
                        // With a width the lines are placed in it, and the text begins where the leftmost one does.
                        var layout = TepCanvasText.LayoutOf(text);
                        at.X -= (anchor.X != 0 ? layout.Left : 0) + anchor.X * layout.Width;
                        at.Y -= anchor.Y * layout.Height;
                    }
                    Canvas.SetLeft(text, at.X);
                    Canvas.SetTop(text, at.Y);
                    layer.Children.Add(text);
                    break;
                }
                case "drawImage":
                    rest ??= CanvasRest.Of(canvas);
                    if (!AddImage(layer, value, rest.IsComing)) rest.Draw = () => RenderWinUICanvas(canvas, commandsJson, colorSpecs, isShape);
                    break;
            }
        }
        drawing.Finish();
        if (rest?.Draw is not null) rest.Timer.Start();
    }

    /// <summary>
    /// While a canvas is drawn again and again, as when its window is resized, its pictures aren't drawn for each size on
    /// the way, only for the one that it comes to rest at. Until then what stands in for them is there alone.
    /// </summary>
    private sealed class CanvasRest
    {
        /// <summary>
        /// How soon after each other two drawings belong to the same change, and how long after the last one it is over.
        /// The first is longer, as a step takes long where drawing does.
        /// </summary>
        private const int Together = 300, Over = 150;
        public readonly Microsoft.UI.Dispatching.DispatcherQueueTimer Timer;
        /// <summary>Draws the canvas once more, when it has pictures that are only stood in for.</summary>
        public Action? Draw;
        public bool IsComing;
        private long _drawn = -Together;

        private CanvasRest(Canvas canvas)
        {
            Timer = canvas.DispatcherQueue.CreateTimer();
            (Timer.Interval, Timer.IsRepeating) = (TimeSpan.FromMilliseconds(Over), false);
            Timer.Tick += (_, _) =>
            {
                _drawn = -Together;
                Draw?.Invoke();
            };
        }

        /// <summary>For a drawing that begins now.</summary>
        public static CanvasRest Of(Canvas canvas)
        {
            var rest = _canvasRests.GetValue(canvas, c => new(c));
            var now = Environment.TickCount64;
            (rest.IsComing, rest._drawn, rest.Draw) = (now - rest._drawn < Together, now, null);
            return rest;
        }
    }

    private static readonly System.Runtime.CompilerServices.ConditionalWeakTable<Canvas, CanvasRest> _canvasRests = new();

    private static readonly System.Runtime.CompilerServices.ConditionalWeakTable<Canvas, TepCanvasPictures> CanvasPictures = new();

    private static bool HasPictures(JsonElement commands) =>
        commands.EnumerateArray().Any(c => c.TryGetProperty("layer", out _) || c.TryGetProperty("clipPath", out _));

    /// <summary>
    /// How far outside of the canvas something can still reach into it. In fours, which are whole pixels at the scales
    /// that Windows offers (steps of 25 %): between two pixels, all that is in a layer would be blurred.
    /// </summary>
    private static double Margin(JsonElement commands) => Math.Min(256, 4 * Math.Ceiling(commands.EnumerateArray()
        .Where(c => c.TryGetProperty("layer", out _)).Sum(c => TepCanvasLayer.From(c.GetProperty("layer").GetProperty("_0"), () => default).Margin) / 4));

    private static double Number(JsonElement element, string name, double fallback = 0) =>
        element.TryGetProperty(name, out var number) && number.ValueKind == JsonValueKind.Number ? number.GetDouble() : fallback;

    private static IEnumerable<GradientStop> Stops(JsonElement gradient, Func<string?> nextColor)
    {
        foreach (var stop in gradient.GetProperty("stops").EnumerateArray())
        {
            TryParseColor(nextColor(), out var color);
            yield return new GradientStop { Color = color, Offset = Number(stop, "location") };
        }
    }

    /// <summary>Puts an element on its layer with the anchor's part of it at the command's point (its top left without one).</summary>
    private static void Place(Canvas layer, FrameworkElement element, JsonElement command, Size size)
    {
        var at = TepCanvasGeometry.PointIn(command, "at");
        var anchor = command.TryGetProperty("anchor", out var a) && a.ValueKind == JsonValueKind.Object
            ? TepCanvasGeometry.PointIn(command, "anchor") : new Point();
        Canvas.SetLeft(element, at.X - anchor.X * size.Width);
        Canvas.SetTop(element, at.Y - anchor.Y * size.Height);
        if (!ReferenceEquals(element.Parent, layer)) layer.Children.Add(element);
    }

    /// <summary>A file's picture for one size: a source draws its file for the size that it is first shown at.</summary>
    private sealed class CanvasPicture(string path, Size size, ImageSource source)
    {
        public readonly string Path = path;
        public readonly Size Size = size;
        public readonly ImageSource Source = source;
        public bool IsOpen;
        public long LastUse;
        private int _shown;
        /// <summary>What stands in for it until it is open, and where: an element doesn't know its parent before it is in a window.</summary>
        private readonly List<(Canvas Layer, Image Image)> _standIns = new();

        public void Add(Image standIn, Canvas layer)
        {
            _standIns.Add((layer, standIn));
            standIn.Unloaded += (_, _) => { if (_standIns.Remove((layer, standIn))) layer.Children.Remove(standIn); };
        }

        public void RemoveStandIns()
        {
            var all = _standIns.ToList();
            _standIns.Clear();
            all.ForEach(s => s.Layer.Children.Remove(s.Image));
        }

        public Image Show(Size laidOut)
        {
            var image = new Image { Source = Source, Stretch = Stretch.Fill };
            if (laidOut.Width > 0 && laidOut.Height > 0) (image.Width, image.Height) = (laidOut.Width, laidOut.Height);
            _shown++;
            // One that nothing shows lets its pixels go, and wouldn't tell when it has them again.
            image.Unloaded += (_, _) => { if (--_shown == 0) Forget(this); };
            return image;
        }
    }

    private static readonly Dictionary<(string Path, Size Size), CanvasPicture> _canvasPictures = new();
    /// <summary>
    /// What stands in for an SVG file's pictures, one for all sizes. Theirs can't: WinUI may draw a source anew when it
    /// is shown at another place, and it can stay blank then. It doesn't do that to one with pixels of its own, but such
    /// a one isn't sharp when it is enlarged, so only the stand-in has them.
    /// </summary>
    private static readonly Dictionary<string, CanvasPicture> _canvasStandIns = new();
    private static long _canvasPictureUses;
    /// <summary>A picture that is resized by dragging has a new size in each step.</summary>
    private const int SizesOfACanvasPicture = 12, AllCanvasPictures = 256;

    private static CanvasPicture CanvasPictureFor(string path, Uri uri, Size size)
    {
        // Canvases redraw as they change, often with the same pictures.
        if (!_canvasPictures.TryGetValue((path, size), out var picture))
        {
            var made = picture = new CanvasPicture(path, size, ImageSourceFor(uri));
            void Opened()
            {
                made.IsOpen = true;
                // The first one is loaded along with the picture, for the sizes after it.
                if (_canvasStandIns.TryGetValue(path, out var other) && !other.IsOpen && other.Source is SvgImageSource loading)
                {
                    loading.Opened += (_, _) => made.RemoveStandIns();
                    return;
                }
                made.RemoveStandIns();
            }
            if (made.Source is SvgImageSource svg) svg.Opened += (_, _) => Opened();
            else if (made.Source is BitmapImage bitmap) bitmap.ImageOpened += (_, _) => Opened();
            var sizes = _canvasPictures.Values.Where(p => p.Path == path).ToList();
            if (sizes.Count >= SizesOfACanvasPicture) Forget(sizes.MinBy(p => p.LastUse)!);
            else if (_canvasPictures.Count >= AllCanvasPictures) Forget(_canvasPictures.Values.MinBy(p => p.LastUse)!);
            _canvasPictures[(path, size)] = picture;
        }
        picture.LastUse = ++_canvasPictureUses;
        return picture;
    }

    private static CanvasPicture? StandInFor(CanvasPicture picture, Uri uri)
    {
        if (picture.Source is not SvgImageSource)
            return _canvasPictures.Values.Where(p => p.IsOpen && p.Path == picture.Path && p.Size.Width > 0)
                .MinBy(p => Math.Abs(p.Size.Width - picture.Size.Width));
        if (!_canvasStandIns.TryGetValue(picture.Path, out var standIn))
        {
            var made = standIn = new CanvasPicture(picture.Path, picture.Size, ImageSourceFor(uri));
            if (made.Source is SvgImageSource svg)
            {
                (svg.RasterizePixelWidth, svg.RasterizePixelHeight) = (Pixels(picture.Size.Width), Pixels(picture.Size.Height));
                svg.Opened += (_, _) => made.IsOpen = true;
            }
            if (_canvasStandIns.Count >= AllCanvasPictures) _canvasStandIns.Remove(_canvasStandIns.Values.MinBy(p => p.LastUse)!.Path);
            _canvasStandIns[picture.Path] = made;
        }
        standIn.LastUse = ++_canvasPictureUses;
        return standIn;
        static double Pixels(double length) => Math.Clamp(Math.Ceiling(length * 2), 1, 1024);
    }

    private static void Forget(CanvasPicture picture)
    {
        var key = (picture.Path, picture.Size);
        if (_canvasPictures.TryGetValue(key, out var kept) && ReferenceEquals(kept, picture)) _canvasPictures.Remove(key);
    }

    /// <summary>Whether that is all. With <paramref name="isPassing"/> it can be what stands in for the picture alone.</summary>
    private static bool AddImage(Canvas layer, JsonElement command, bool isPassing)
    {
        var name = command.TryGetProperty("name", out var n) ? n.GetString() : null;
        if (string.IsNullOrEmpty(name) || ImageLocation(name) is not { } location || !Uri.TryCreate(location, UriKind.Absolute, out var uri)) return true;
        var size = command.TryGetProperty("size", out var s) && s.ValueKind == JsonValueKind.Object
            ? new Size(Math.Max(Number(s, "width"), 0), Math.Max(Number(s, "height"), 0)) : new Size();
        if (isPassing && size.Width > 0 && size.Height > 0 && _canvasStandIns.TryGetValue(location, out var alone) && alone.IsOpen &&
            !(_canvasPictures.TryGetValue((location, size), out var ready) && ready.IsOpen))
        {
            alone.LastUse = ++_canvasPictureUses;
            Place(layer, alone.Show(size), command, size);
            return false;
        }
        var picture = CanvasPictureFor(location, uri, size);
        var image = picture.Show(size);
        if (size.Width > 0 && size.Height > 0)
        {
            // It is loaded once it is shown. Until then there is another one of the file below it.
            if (!picture.IsOpen && StandInFor(picture, uri) is { } other)
            {
                var standIn = other.Show(size);
                Place(layer, standIn, command, size);
                picture.Add(standIn, layer);
            }
            Place(layer, image, command, size);
            return true;
        }
        // Its own size, known once it is loaded.
        image.Stretch = Stretch.None;
        Place(layer, image, command, new Size());
        KeepAnchored(layer, image, command);
        return true;
    }

    private static void KeepAnchored(Canvas layer, FrameworkElement element, JsonElement command)
    {
        var kept = command.Clone(); // the document it is from is gone by then
        element.SizeChanged += (_, e) => Place(layer, element, kept, e.NewSize);
    }

    /// <summary>A path filled or outlined with the gradient in the command's "paint".</summary>
    private static void AddPaintedPath(Canvas layer, JsonElement command, List<GradientStop> stops, JsonElement? stroke, bool evenOdd)
    {
        if (stops.Count == 0 || TepCanvasGeometry.From(command.GetProperty("path")) is not { } geometry) return;
        if (evenOdd) geometry.FillRule = FillRule.EvenOdd;
        var paint = command.GetProperty("paint");
        var start = TepCanvasGeometry.PointIn(paint, "start");
        Brush brush;
        switch (paint.GetProperty("kind").GetString())
        {
            case "linear":
                var linear = new LinearGradientBrush
                {
                    MappingMode = BrushMappingMode.Absolute, StartPoint = start, EndPoint = TepCanvasGeometry.PointIn(paint, "end"),
                };
                stops.ForEach(linear.GradientStops.Add);
                brush = linear;
                break;
            case "radial":
                var radius = Math.Max(Number(paint, "radius"), 0.001);
                var radial = new RadialGradientBrush
                {
                    MappingMode = BrushMappingMode.Absolute, Center = start, GradientOrigin = start,
                    RadiusX = radius, RadiusY = Math.Max(radius * Number(paint, "yScale", 1), 0.001),
                };
                stops.ForEach(radial.GradientStops.Add);
                brush = radial;
                break;
            case "angular":
                // An image brush covers the box of what it paints: for an outline, with the half of it that is outside.
                var box = geometry.Bounds;
                var outside = stroke is { } line ? Number(line, "lineWidth", 1) / 2 : 0;
                box = new Rect(box.X - outside, box.Y - outside, box.Width + 2 * outside, box.Height + 2 * outside);
                brush = AngularBrush(stops, start, Number(paint, "angle"), box);
                break;
            default:
                brush = new SolidColorBrush(stops[0].Color);
                break;
        }
        if (stroke is { } ends) AddPath(layer, geometry, null, brush, ends);
        else AddPath(layer, geometry, brush);
    }

    /// <summary>WinUI has no brush whose colors go around a point, so they are drawn as a picture of <paramref name="box"/>.</summary>
    private static ImageBrush AngularBrush(List<GradientStop> stops, Point center, double angle, Rect box)
    {
        // Two pixels for a point are sharp on most displays; what is large is stretched.
        int Pixels(double length) => (int)Math.Clamp(Math.Ceiling(length * 2), 1, 1024);
        var (width, height) = (Pixels(box.Width), Pixels(box.Height));
        var around = new byte[2048][];
        for (var i = 0; i < around.Length; i++) around[i] = Premultiplied(stops, (i + 0.5) / around.Length);
        var pixels = new byte[width * height * 4];
        for (var y = 0; y < height; y++)
        {
            var down = box.Y + (y + 0.5) * box.Height / height - center.Y;
            for (var x = 0; x < width; x++)
            {
                var turn = (Math.Atan2(down, box.X + (x + 0.5) * box.Width / width - center.X) - angle) / (2 * Math.PI);
                around[Math.Min((int)((turn - Math.Floor(turn)) * around.Length), around.Length - 1)].CopyTo(pixels, (y * width + x) * 4);
            }
        }
        var bitmap = new WriteableBitmap(width, height);
        System.Runtime.InteropServices.WindowsRuntime.WindowsRuntimeBufferExtensions.CopyTo(pixels, bitmap.PixelBuffer);
        return new ImageBrush { ImageSource = bitmap, Stretch = Stretch.Fill };
    }

    /// <summary>The color at a part of the way through the stops, as WinUI takes it in pictures: premultiplied BGRA.</summary>
    private static byte[] Premultiplied(List<GradientStop> stops, double at)
    {
        var next = stops.FindIndex(s => s.Offset >= at);
        var (from, to) = (stops[next < 0 ? ^1 : Math.Max(next - 1, 0)], stops[next < 0 ? ^1 : next]);
        var part = to.Offset > from.Offset ? (at - from.Offset) / (to.Offset - from.Offset) : 1;
        double Mix(byte a, byte b) => a + (b - a) * part;
        var alpha = Mix(from.Color.A, to.Color.A);
        byte Channel(byte a, byte b) => (byte)Math.Round(Mix(a, b) * alpha / 255);
        return new[] { Channel(from.Color.B, to.Color.B), Channel(from.Color.G, to.Color.G), Channel(from.Color.R, to.Color.R), (byte)Math.Round(alpha) };
    }

    private static void AddPath(Canvas layer, JsonElement command, Brush? fill = null, Brush? stroke = null)
    {
        if (command.TryGetProperty("path", out var elements) && elements.ValueKind == JsonValueKind.Array &&
            TepCanvasGeometry.From(elements) is { } geometry) AddPath(layer, geometry, fill, stroke, command);
    }

    /// <summary><paramref name="command"/> has the width, dashes and ends of the outline.</summary>
    private static void AddPath(Canvas layer, PathGeometry geometry, Brush? fill, Brush? stroke = null, JsonElement command = default)
    {
        var shape = new Microsoft.UI.Xaml.Shapes.Path { Data = geometry, Fill = fill, Stroke = stroke };
        if (stroke is not null)
        {
            var width = Number(command, "lineWidth", 1);
            shape.StrokeThickness = width;
            if (command.TryGetProperty("ends", out var ends) && ends.ValueKind == JsonValueKind.Object)
            {
                var cap = Name(ends, "cap") switch { "round" => PenLineCap.Round, "square" => PenLineCap.Square, _ => PenLineCap.Flat };
                (shape.StrokeStartLineCap, shape.StrokeEndLineCap, shape.StrokeDashCap) = (cap, cap, cap);
                shape.StrokeLineJoin = Name(ends, "join") switch { "round" => PenLineJoin.Round, "bevel" => PenLineJoin.Bevel, _ => PenLineJoin.Miter };
                shape.StrokeMiterLimit = Math.Max(Number(ends, "miterLimit", 10), 1);
                if (width > 0) shape.StrokeDashOffset = Number(ends, "dashPhase") / width;
            }
            if (width > 0 && command.TryGetProperty("dash", out var dash) && dash.ValueKind == JsonValueKind.Array && dash.GetArrayLength() > 0)
            {
                // WinUI counts dashes in line widths.
                var pattern = new DoubleCollection();
                // An odd list repeats, so its dashes and gaps swap every time around.
                for (var pass = 0; pass <= dash.GetArrayLength() % 2; pass++)
                {
                    foreach (var length in dash.EnumerateArray()) pattern.Add(length.GetDouble() / width);
                }
                shape.StrokeDashArray = pattern;
            }
        }
        layer.Children.Add(shape);

        static string? Name(JsonElement ends, string property) =>
            ends.TryGetProperty(property, out var name) && name.ValueKind == JsonValueKind.String ? name.GetString() : null;
    }
}
