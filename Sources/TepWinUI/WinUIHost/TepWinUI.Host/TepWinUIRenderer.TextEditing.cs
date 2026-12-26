using System.Runtime.CompilerServices;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;
using Windows.UI;

namespace TepWinUI.Host;

// What is selected in text fields, and editors for text whose parts look different (strata-rzy9).
public sealed partial class TepWinUIRenderer
{
    private sealed class FieldSelection
    {
        /// <summary>The app wants to know what is selected.</summary>
        public bool IsAsked, IsQueued;
        /// <summary>What the app asked for last. Asking for the same again isn't a wish to go back to it.</summary>
        public IReadOnlyList<int>? Wanted;
        /// <summary>What the field and the app last agreed on.</summary>
        public (int, int) Known;
    }

    private readonly ConditionalWeakTable<Control, FieldSelection> _fieldSelections = new();
    private readonly ConditionalWeakTable<TepRichEditor, TepWinUIWidgetNode> _richEditors = new();

    private static string TextIn(Control field) => field is TepRichEditor editor ? editor.PlainText : WithNewlines(((TextBox)field).Text);

    private static (int Start, int End) SelectedIn(Control field) => field switch
    {
        TepRichEditor editor => editor.Selected,
        TextBox box => (box.SelectionStart, box.SelectionStart + box.SelectionLength),
        _ => default,
    };

    private void ApplyTextSelection(Control field, TepWinUIWidgetNode node, bool hasNewText)
    {
        var selection = _fieldSelections.GetOrCreateValue(field);
        if (!selection.IsAsked) selection.Known = SelectedIn(field);
        selection.IsAsked = node.TextSelection is not null;
        if (node.TextSelection is not { } wanted) { selection.Wanted = null; return; }
        if (!hasNewText && selection.Wanted?.SequenceEqual(wanted) == true) return;
        selection.Wanted = wanted;
        if (wanted.Count != 2) return;
        var length = TextIn(field).Length;
        var start = Math.Clamp(wanted[0], 0, length);
        var end = Math.Clamp(wanted[1], start, length);
        selection.Known = (start, end);
        if (SelectedIn(field) == (start, end)) return;
        if (field is TepRichEditor editor) editor.Selected = (start, end);
        else ((TextBox)field).Select(start, end - start);
    }

    /// <summary>Tells the app once the field is through with a key or a press, with the text first.</summary>
    /// <remarks>The text is that of <paramref name="owner"/>, for the field in a search box.</remarks>
    private void QueueSelectionReport(ulong handle, Control field, Control? owner = null)
    {
        if (!_fieldSelections.TryGetValue(field, out var selection) || !selection.IsAsked || selection.IsQueued) return;
        selection.IsQueued = field.DispatcherQueue.TryEnqueue(() =>
        {
            selection.IsQueued = false;
            if (!selection.IsAsked || field is TepRichEditor { IsComposing: true }) return;
            ReportText(handle, owner ?? field, TextIn(field));
            var now = SelectedIn(field);
            if (now == selection.Known) return;
            selection.Known = now;
            _events.SendTextSelectionChanged(handle, now.Start, now.End);
        });
    }

    private TepRichEditor MakeRichEditor(ulong handle)
    {
        var editor = new TepRichEditor();
        void Report()
        {
            if (!editor.IsComposing) ReportText(handle, editor, editor.PlainText);
        }
        editor.TextChanged += (_, _) => Report();
        editor.SelectionChanged += (_, _) => QueueSelectionReport(handle, editor);
        editor.TextCompositionEnded += (_, _) => editor.DispatcherQueue.TryEnqueue(() =>
        {
            Report();
            QueueSelectionReport(handle, editor);
        });
        editor.LooksLost += () =>
        {
            if (!_richEditors.TryGetValue(editor, out var node)) return;
            var hadNothing = !editor.Document.CanUndo();
            editor.ForgetLooks();
            ShowRuns(editor, node);
            if (hadNothing) editor.ForgetTyping();
        };
        editor.GotFocus += (_, _) =>
        {
            if (!_isApplyingProperties) _events.SendFocusChanged(handle, true);
        };
        editor.LostFocus += (_, _) =>
        {
            if (!_isApplyingProperties) _events.SendFocusChanged(handle, false);
        };
        return editor;
    }

    private void ApplyRichEditor(TepRichEditor editor, TepWinUIWidgetNode node)
    {
        ApplyTextFieldStyle(editor, node.TextFieldStyle);
        editor.PlaceholderText = node.Placeholder ?? string.Empty;
        // What an input method is at is told when it is done, and the answer brings the looks.
        if (editor.IsComposing) return;
        var newText = TextToShow(editor, editor.PlainText, node.Text);
        if (newText is not null) editor.ShowText(WithNewlines(newText));
        _richEditors.AddOrUpdate(editor, node);
        ShowRuns(editor, node);
        if (newText is not null) editor.ForgetTyping();
        ApplyTextSelection(editor, node, hasNewText: newText is not null);
    }

    private void ShowRuns(TepRichEditor editor, TepWinUIWidgetNode node)
    {
        // Typing that the app has yet to hear about is answered with its looks.
        if (editor.IsComposing || editor.PlainText != WithNewlines(node.Text ?? string.Empty)) return;
        var link = Application.Current.Resources["AccentTextFillColorPrimaryBrush"] as SolidColorBrush;
        editor.ShowRuns(node.TextRuns ?? [], ColorFrom, weight => ParseFontWeight(weight).Weight, link?.Color ?? Microsoft.UI.Colors.Blue);
    }

    private Color? ColorFrom(string? spec) => BrushFrom(spec) is SolidColorBrush brush ? brush.Color : null;
}
