using System.Runtime.CompilerServices;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Documents;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;
using Windows.UI.Text;

namespace TepWinUI.Host;

// Text whose parts differ in style, or that has links (strata-akh.23).
public sealed partial class TepWinUIRenderer
{
    private sealed record StyledText(ulong Handle, IReadOnlyList<TepWinUITextRun> Runs, double FontSize, ElementTheme Theme);

    private readonly ConditionalWeakTable<TextBlock, StyledText> _styledTexts = new();

    /// <summary>Shows the node's text, in parts when it has them. Called once the block has its own font.</summary>
    private void ApplyText(TextBlock block, TepWinUIWidgetNode node)
    {
        var styled = _styledTexts.TryGetValue(block, out var shown);
        if (node.TextRuns is not { Count: > 0 } runs)
        {
            if (styled)
            {
                _styledTexts.Remove(block);
                block.TextHighlighters.Clear();
                block.Inlines.Clear();
            }
            block.Text = node.Text ?? string.Empty;
            return;
        }

        // The characters of the icon fonts mean nothing when read out.
        if (string.IsNullOrEmpty(node.AutomationName) && runs.Any(run => run.IsSymbol))
            SetOptional(block, Microsoft.UI.Xaml.Automation.AutomationProperties.NameProperty, node.SpokenText);

        // Parts made anew would take the keyboard focus off a link and drop the selection.
        if (styled && shown!.Handle == node.Handle && shown.FontSize == block.FontSize &&
            shown.Theme == _appliedTheme && shown.Runs.SequenceEqual(runs)) return;
        _styledTexts.AddOrUpdate(block, new StyledText(node.Handle, runs, block.FontSize, _appliedTheme));

        block.TextHighlighters.Clear();
        block.Inlines.Clear();
        var start = 0;
        foreach (var run in runs)
        {
            var part = StyledRun(run, block.FontSize);
            if (run.Link is { } address)
            {
                // The view decides what a press does (openURL), so there is no NavigateUri.
                var link = new Hyperlink { UnderlineStyle = UnderlineStyle.Single };
                var handle = node.Handle;
                link.Click += (_, _) => _events.SendTextChanged(handle, address);
                link.Inlines.Add(part);
                block.Inlines.Add(link);
            }
            else
            {
                block.Inlines.Add(part);
            }
            if (BrushFrom(run.BackgroundHex) is { } background && part.Text.Length > 0)
            {
                var highlighter = new TextHighlighter { Background = background };
                // A highlighter draws its text in the system's highlight color unless given one.
                highlighter.Foreground = BrushFrom(run.ForegroundHex) ?? block.Foreground;
                highlighter.Ranges.Add(new TextRange { StartIndex = start, Length = part.Text.Length });
                block.TextHighlighters.Add(highlighter);
            }
            start += part.Text.Length;
        }
    }

    private static Run StyledRun(TepWinUITextRun run, double blockFontSize)
    {
        var part = new Run { Text = run.Text };
        if (run.FontSize is double size) part.FontSize = size;
        if (run.FluentFontWeight is { } weight) part.FontWeight = ParseFontWeight(weight);
        if (run.IsItalic is bool italic) part.FontStyle = italic ? FontStyle.Italic : FontStyle.Normal;
        if (run.IsMonospaced) part.FontFamily = new FontFamily("Cascadia Mono");
        if (run.IsSymbol)
        {
            // An inline element isn't possible in a TextBlock, but a symbol is a character of an icon font.
            (part.FontFamily, part.Text) = SymbolGlyph(run.FluentIcon, run.FluentGlyph);
            // At the size of the text: an icon stands on the baseline, so a larger one sits too high.
            // The fonts have one weight; another one would be drawn by smearing it.
            part.FontWeight = Microsoft.UI.Text.FontWeights.Normal;
            part.FontStyle = FontStyle.Normal;
        }
        if (BrushFrom(run.ForegroundHex) is { } foreground) part.Foreground = foreground;
        var lines = TextDecorations.None;
        if (run.IsUnderlined) lines |= TextDecorations.Underline;
        if (run.IsStruckThrough) lines |= TextDecorations.Strikethrough;
        if (lines != TextDecorations.None) part.TextDecorations = lines;
        // WinUI counts letter spacing in thousandths of the font size.
        var fontSize = run.FontSize ?? blockFontSize;
        if (run.Tracking is double tracking && fontSize > 0) part.CharacterSpacing = (int)Math.Round(tracking / fontSize * 1000);
        return part;
    }
}
