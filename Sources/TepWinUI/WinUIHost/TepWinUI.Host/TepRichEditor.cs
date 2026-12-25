using Microsoft.UI.Input;
using Microsoft.UI.Text;
using Microsoft.UI.Xaml.Controls;
using TepWinUI.Core;
using Windows.ApplicationModel.DataTransfer;
using Windows.System;
using Windows.UI;
using Windows.UI.Core;

namespace TepWinUI.Host;

/// <summary>
/// An editor for text whose parts look different. The app decides about the looks: typing is told
/// as plain text, and the answer says how each part looks.
/// </summary>
internal sealed class TepRichEditor : RichEditBox
{
    private (IReadOnlyList<TepWinUITextRun> Runs, string Text, ITextCharacterFormat Usual)? _shown;

    public TepRichEditor()
    {
        // The control gives all of its text the theme's color as it loads and when the theme changes.
        Loaded += (_, _) => LooksLost?.Invoke();
        ActualThemeChanged += (_, _) => DispatcherQueue.TryEnqueue(() => LooksLost?.Invoke());
        // Ctrl+B would change the looks without the app knowing.
        DisabledFormattingAccelerators = DisabledFormattingAccelerators.All;
        Paste += async (_, e) =>
        {
            // Not the looks that the text had elsewhere.
            e.Handled = true;
            try
            {
                var content = Clipboard.GetContent();
                if (content.Contains(StandardDataFormats.Text)) Document.Selection.TypeText(ForDocument(await content.GetTextAsync()));
            }
            catch (System.Runtime.InteropServices.COMException) { } // another app has the clipboard
        };
        TextCompositionStarted += (_, _) => IsComposing = true;
        TextCompositionEnded += (_, _) => IsComposing = false;
        PreviewKeyDown += (_, e) =>
        {
            if (!IsDown(VirtualKey.Control) || IsDown(VirtualKey.Menu)) return;
            var isRedo = e.Key == VirtualKey.Y || (e.Key == VirtualKey.Z && IsDown(VirtualKey.Shift));
            if (!isRedo && e.Key != VirtualKey.Z) return;
            if (isRedo) RedoTyping(); else UndoTyping();
            e.Handled = true;
        };
    }

    /// <summary>The control changed how the text looks: forgotten here, and to be shown again.</summary>
    public event Action? LooksLost;

    public void ForgetLooks() => _shown = null;

    /// <summary>An input method is putting a character together: the text isn't final, and changing it would end that.</summary>
    public bool IsComposing { get; private set; }

    /// <summary>The text with SwiftUI's line ends.</summary>
    public string PlainText
    {
        get
        {
            Document.GetText(TextGetOptions.None, out var text);
            // The document ends in a line end of its own.
            if (text.EndsWith('\r')) text = text[..^1];
            return text.Replace('\r', '\n').Replace('\v', '\n');
        }
    }

    public (int Start, int End) Selected
    {
        get
        {
            var length = PlainText.Length;
            var selection = Document.Selection;
            return (Math.Min(selection.StartPosition, length), Math.Min(selection.EndPosition, length));
        }
        set
        {
            Document.Selection.SetRange(value.Start, value.End);
            Document.Selection.ScrollIntoView(PointOptions.Start);
        }
    }

    /// <summary>Undoes typing. How parts look comes from the app, so those steps are passed over.</summary>
    public void UndoTyping()
    {
        for (var before = PlainText; Document.CanUndo() && PlainText == before;) Document.Undo();
    }

    public void RedoTyping()
    {
        for (var before = PlainText; Document.CanRedo() && PlainText == before;) Document.Redo();
    }

    /// <summary>Shows a text from the app. Only what differs is replaced, which leaves the cursor in its place.</summary>
    public void ShowText(string text)
    {
        var old = PlainText;
        var most = Math.Min(old.Length, text.Length);
        var same = 0;
        while (same < most && old[same] == text[same]) same++;
        if (same > 0 && char.IsHighSurrogate(old[same - 1])) same--;
        var end = 0;
        while (end < most - same && old[^(end + 1)] == text[^(end + 1)]) end++;
        if (end > 0 && char.IsLowSurrogate(old[^end])) end--;
        Document.GetRange(same, old.Length - end).SetText(TextSetOptions.None, ForDocument(text[same..^end]));
    }

    /// <summary>Undoing starts anew, as when a TextBox is given a text.</summary>
    public void ForgetTyping()
    {
        var limit = Document.UndoLimit;
        Document.UndoLimit = 0;
        Document.UndoLimit = limit;
    }

    /// <summary>Gives each part its looks. What looks right already is left alone, so typing can be undone.</summary>
    public void ShowRuns(IReadOnlyList<TepWinUITextRun> runs, Func<string?, Color?> colorOf, Func<string, ushort> weightOf, Color linkColor)
    {
        var text = PlainText;
        var usual = Document.GetDefaultCharacterFormat();
        if (_shown is { } shown && shown.Text == text && shown.Runs.SequenceEqual(runs) && shown.Usual.IsEqual(usual) && _linkColor == linkColor) return;
        (_shown, _linkColor) = ((runs, text, usual.GetClone()), linkColor);
        Document.BatchDisplayUpdates();
        Document.BeginUndoGroup();
        try
        {
            var start = 0;
            foreach (var run in runs)
            {
                var end = Math.Min(start + run.Text.Length, text.Length);
                if (start < end) Style(Document.GetRange(start, end).CharacterFormat, run, usual, colorOf, weightOf, linkColor);
                start = end;
            }
            if (runs.Count == 0 && text.Length > 0) Style(Document.GetRange(0, text.Length).CharacterFormat, new(text), usual, colorOf, weightOf, linkColor);
        }
        finally
        {
            Document.EndUndoGroup();
            Document.ApplyDisplayUpdates();
        }
    }

    private Color _linkColor;

    private static void Style(
        ITextCharacterFormat now, TepWinUITextRun run, ITextCharacterFormat usual, Func<string?, Color?> colorOf, Func<string, ushort> weightOf, Color linkColor)
    {
        // Documents count in points, 72 to an inch, and WinUI in 96ths.
        var size = run.FontSize is { } given ? (float)(given * 0.75) : usual.Size;
        if (Math.Abs(now.Size - size) > 0.3) now.Size = size;
        var name = run.IsMonospaced ? "Cascadia Mono" : usual.Name;
        if (now.Name != name) now.Name = name;
        var weight = run.FluentFontWeight is { } heavy ? weightOf(heavy) : usual.Weight;
        if (now.Weight != weight) now.Weight = weight;
        var italic = run.IsItalic == true ? FormatEffect.On : FormatEffect.Off;
        if (now.Italic != italic) now.Italic = italic;
        var underline = run.IsUnderlined || run.Link is not null ? UnderlineType.Single : UnderlineType.None;
        if (now.Underline != underline) now.Underline = underline;
        var struck = run.IsStruckThrough ? FormatEffect.On : FormatEffect.Off;
        if (now.Strikethrough != struck) now.Strikethrough = struck;
        var spacing = (float)((run.Tracking ?? 0) * 0.75);
        if (Math.Abs(now.Spacing - spacing) > 0.05) now.Spacing = spacing;
        var color = colorOf(run.ForegroundHex) ?? (run.Link is null ? usual.ForegroundColor : linkColor);
        if (now.ForegroundColor != color) now.ForegroundColor = color;
        var background = colorOf(run.BackgroundHex) ?? usual.BackgroundColor;
        if (now.BackgroundColor != background) now.BackgroundColor = background;
    }

    private static string ForDocument(string text) => text.Replace("\r\n", "\r").Replace('\n', '\r');

    private static bool IsDown(VirtualKey key) => InputKeyboardSource.GetKeyStateForCurrentThread(key).HasFlag(CoreVirtualKeyStates.Down);
}
