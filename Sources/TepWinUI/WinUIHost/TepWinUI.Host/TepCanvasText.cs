using System.Text;
using System.Text.Json;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Documents;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;
using Windows.Foundation;
using Windows.UI.Text;

namespace TepWinUI.Host;

/// <summary>
/// The texts of canvases, with several styles or lines (CanvasText in Swift). Swift asks where the lines and
/// characters are while it draws, and hears it from a TextBlock like the one that then shows them.
/// </summary>
internal static class TepCanvasText
{
    private static Windows.UI.ViewManagement.UISettings? _settings;

    /// <summary>Has Swift ask here. Again when the person changes the size of text, for the earlier answers are wrong then.</summary>
    public static void AnswerSwift()
    {
        TepWinUINativeBridge.SetTextMeasurer(Layout);
        if (_settings is not null) return;
        _settings = new Windows.UI.ViewManagement.UISettings();
        var queue = DispatcherQueue.GetForCurrentThread();
        _settings.TextScaleFactorChanged += (_, _) => queue.TryEnqueue(AnswerSwift);
    }

    /// <summary>The text as a block. The colors are asked for in their order, each run's own and then the one behind it.</summary>
    public static TextBlock Block(JsonElement text, Func<Brush?>? nextColor = null)
    {
        // Rounded to whole pixels it would be another size on another screen, and before it is on one.
        var block = new TextBlock { UseLayoutRounding = false };
        var start = 0;
        foreach (var each in text.GetProperty("runs").EnumerateArray())
        {
            var size = Math.Max(Number(each, "size") ?? 14, 0.1);
            var run = new Run { Text = each.GetProperty("text").GetString() ?? string.Empty, FontSize = size };
            if (start == 0) block.FontSize = size;
            run.FontWeight = new FontWeight((ushort)Math.Clamp(Number(each, "weight") ?? 400, 1, 999));
            if (Is(each, "isItalic")) run.FontStyle = FontStyle.Italic;
            if (Is(each, "isMonospaced")) run.FontFamily = new FontFamily("Cascadia Mono");
            var decorations = TextDecorations.None;
            if (Is(each, "isUnderlined")) decorations |= TextDecorations.Underline;
            if (Is(each, "isStruckThrough")) decorations |= TextDecorations.Strikethrough;
            if (decorations != TextDecorations.None) run.TextDecorations = decorations;
            // Counted in thousandths of the font size.
            if (Number(each, "tracking") is { } tracking) run.CharacterSpacing = (int)Math.Round(tracking / size * 1000);
            if (nextColor is not null)
            {
                run.Foreground = nextColor();
                if (each.TryGetProperty("background", out var behind) && behind.ValueKind == JsonValueKind.Object)
                {
                    var highlighter = new TextHighlighter { Background = nextColor(), Foreground = run.Foreground };
                    highlighter.Ranges.Add(new TextRange { StartIndex = start, Length = run.Text.Length });
                    if (run.Text.Length > 0) block.TextHighlighters.Add(highlighter);
                }
            }
            block.Inlines.Add(run);
            start += run.Text.Length;
        }
        if (Number(text, "width") is { } width)
        {
            block.TextWrapping = TextWrapping.Wrap;
            block.Width = Math.Max(width, 1);
            block.TextAlignment = Number(text, "alignment") switch { 1 => TextAlignment.Center, 2 => TextAlignment.Right, _ => TextAlignment.Left };
        }
        if (Number(text, "lineLimit") is { } limit)
        {
            block.MaxLines = Math.Max((int)limit, 1);
            block.TextTrimming = TextTrimming.CharacterEllipsis;
        }
        block.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
        block.Arrange(new Rect(new Point(), block.DesiredSize));
        return block;
    }

    private static string Layout(string json)
    {
        using var text = JsonDocument.Parse(json);
        var layout = LayoutOf(Block(text.RootElement));
        using var stream = new MemoryStream();
        using (var writer = new Utf8JsonWriter(stream)) JsonSerializer.Serialize(writer, layout, Options);
        return Encoding.UTF8.GetString(stream.ToArray());
    }

    private static readonly JsonSerializerOptions Options = new() { PropertyNamingPolicy = JsonNamingPolicy.CamelCase };

    public sealed record Line(int Start, int End, double X, double Baseline, double Width, double Ascent, double Descent, double[] Edges);

    public sealed record TextLayout(double Width, double Height, bool IsTruncated, IReadOnlyList<Line> Lines)
    {
        /// <summary>Where the leftmost line begins.</summary>
        public double Left => Lines.Count == 0 ? 0 : Lines.Min(line => line.X);
    }

    /// <summary>Where the lines and characters of an arranged block are. Each caret position tells its line's top and height.</summary>
    public static TextLayout LayoutOf(TextBlock block)
    {
        var runs = block.Inlines.OfType<Run>().Where(run => run.Text.Length > 0).ToList();
        var text = string.Concat(runs.Select(run => run.Text));
        if (text.Length == 0)
            return new TextLayout(0, block.ActualHeight, false, new[] { new Line(0, 0, 0, block.BaselineOffset, 0, block.BaselineOffset, block.ActualHeight - block.BaselineOffset, new double[1]) });

        // The place before each character and the one behind it: at the end of a line they are on different lines.
        var (before, behind) = (new List<Rect>(text.Length + 1), new List<Rect>(text.Length));
        foreach (var run in runs)
        {
            for (var i = 0; i < run.Text.Length; i++)
            {
                before.Add(Caret(run, i, LogicalDirection.Forward));
                behind.Add(Caret(run, i + 1, LogicalDirection.Backward));
            }
        }
        before.Add(Caret(runs[^1], runs[^1].Text.Length, LogicalDirection.Forward));

        // What was cut off is nowhere.
        var shown = before.FindIndex(place => place.Height <= 0) is var cut && cut >= 0 ? cut : text.Length;
        var first = before[0];
        var above = first.Height > 0 ? Math.Clamp((block.BaselineOffset - first.Y) / first.Height, 0, 1) : 0.8;
        var lines = new List<Line>();
        for (var start = 0; start < shown || start == text.Length && text[^1] == '\n' && shown == text.Length;)
        {
            var line = before[start];
            var end = start + 1;
            while (end < shown && before[end].Y <= line.Y + 0.1) end++;
            end = Math.Min(end, shown);
            var edges = new double[end - start + 1];
            for (var i = start; i < end; i++) edges[i - start] = before[i].X;
            edges[^1] = end > start ? behind[end - 1].X : line.X;
            var inked = end;
            while (inked > start && char.IsWhiteSpace(text[inked - 1])) inked--;
            var far = edges[inked - start];
            lines.Add(new Line(
                start, end, Math.Min(edges[0], far), line.Y + above * line.Height, Math.Abs(far - edges[0]),
                above * line.Height, (1 - above) * line.Height, edges));
            if (start == text.Length) break;
            start = end;
        }
        return new TextLayout(lines.Count == 0 ? 0 : lines.Max(line => line.Width), block.ActualHeight, block.IsTextTrimmed || shown < text.Length, lines);
    }

    private static Rect Caret(Run run, int offset, LogicalDirection side) =>
        run.ContentStart.GetPositionAtOffset(offset, LogicalDirection.Forward)?.GetCharacterRect(side) ?? new Rect();

    private static double? Number(JsonElement element, string name) =>
        element.TryGetProperty(name, out var number) && number.ValueKind == JsonValueKind.Number ? number.GetDouble() : null;

    private static bool Is(JsonElement element, string name) => element.TryGetProperty(name, out var value) && value.ValueKind == JsonValueKind.True;
}
