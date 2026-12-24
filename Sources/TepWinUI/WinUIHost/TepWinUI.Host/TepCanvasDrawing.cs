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
    /// <paramref name="colorSpecs"/> are the commands' colors in the order they are used.
    /// </summary>
    private static void RenderWinUICanvas(Canvas canvas, string? commandsJson, IReadOnlyList<string>? colorSpecs)
    {
        canvas.Children.Clear();
        if (string.IsNullOrWhiteSpace(commandsJson)) return;
        using var doc = JsonDocument.Parse(commandsJson);
        if (doc.RootElement.ValueKind != JsonValueKind.Array) return;

        var colors = new Queue<string>(colorSpecs ?? Array.Empty<string>());
        string? NextColor() => colors.TryDequeue(out var spec) ? spec : null;
        Brush NextBrush() => BrushFrom(NextColor() ?? "theme:TextFillColorPrimaryBrush") ?? new SolidColorBrush(Microsoft.UI.Colors.Black);

        var layer = canvas;
        var saved = new Stack<Canvas>();
        void Enter(Canvas inner)
        {
            layer.Children.Add(inner);
            layer = inner;
        }
        void Move(Transform transform) => Enter(new Canvas { RenderTransform = transform });

        foreach (var command in doc.RootElement.EnumerateArray())
        {
            var property = command.EnumerateObject().FirstOrDefault();
            var value = property.Value;
            switch (property.Name)
            {
                case "save":
                    saved.Push(layer);
                    break;
                case "restore":
                    if (saved.TryPop(out var before)) layer = before;
                    break;
                case "translate":
                    Move(new TranslateTransform { X = Number(value, "x"), Y = Number(value, "y") });
                    break;
                case "scale":
                    Move(new ScaleTransform { ScaleX = Number(value, "x"), ScaleY = Number(value, "y") });
                    break;
                case "rotate":
                    Move(new RotateTransform { Angle = Number(value, "radians") * 180 / Math.PI });
                    break;
                case "clip":
                    Enter(new Canvas { Clip = new RectangleGeometry { Rect = TepCanvasGeometry.RectIn(value, "rect") } });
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
                case "drawText":
                {
                    var text = new TextBlock
                    {
                        Text = value.TryGetProperty("text", out var t) ? t.GetString() ?? string.Empty : string.Empty,
                        FontSize = Math.Max(Number(value, "fontSize", 14), 0.1),
                        Foreground = NextBrush(),
                    };
                    if (value.TryGetProperty("isBold", out var bold) && bold.ValueKind == JsonValueKind.True) text.FontWeight = FontWeights.Bold;
                    text.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
                    Place(layer, text, value, text.DesiredSize);
                    KeepAnchored(layer, text, value); // it can measure differently in the window
                    break;
                }
                case "drawImage":
                    AddImage(layer, value);
                    break;
            }
        }
    }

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

    private static readonly Dictionary<(string Path, Size Size), ImageSource> _canvasImages = new();

    private static void AddImage(Canvas layer, JsonElement command)
    {
        var name = command.TryGetProperty("name", out var n) ? n.GetString() : null;
        if (string.IsNullOrEmpty(name) || ImageLocation(name) is not { } location || !Uri.TryCreate(location, UriKind.Absolute, out var uri)) return;
        var size = command.TryGetProperty("size", out var s) && s.ValueKind == JsonValueKind.Object
            ? new Size(Math.Max(Number(s, "width"), 0), Math.Max(Number(s, "height"), 0)) : new Size();
        // Canvases redraw as they change, often with the same pictures.
        if (!_canvasImages.TryGetValue((location, size), out var source))
        {
            if (_canvasImages.Count > 256) _canvasImages.Clear();
            source = _canvasImages[(location, size)] = ImageSourceFor(uri);
        }
        var image = new Image { Source = source, Stretch = Stretch.Fill };
        if (size.Width > 0 && size.Height > 0)
        {
            (image.Width, image.Height) = (size.Width, size.Height);
            Place(layer, image, command, size);
            return;
        }
        // Its own size, known once it is loaded.
        image.Stretch = Stretch.None;
        Place(layer, image, command, new Size());
        KeepAnchored(layer, image, command);
    }

    private static void KeepAnchored(Canvas layer, FrameworkElement element, JsonElement command)
    {
        var kept = command.Clone(); // the document it is from is gone by then
        element.SizeChanged += (_, e) => Place(layer, element, kept, e.NewSize);
    }

    private static void AddPath(Canvas layer, JsonElement command, Brush? fill = null, Brush? stroke = null)
    {
        if (!command.TryGetProperty("path", out var elements) || elements.ValueKind != JsonValueKind.Array ||
            TepCanvasGeometry.From(elements) is not { } geometry) return;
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
