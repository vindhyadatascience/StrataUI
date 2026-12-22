using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Controls.Primitives;
using TepWinUI.Core;

namespace TepWinUI.Host;

/// <summary>
/// SwiftUI presentations: <c>.alert</c>, <c>.confirmationDialog</c> and <c>.sheet</c> show as a
/// <see cref="ContentDialog"/>; <c>.popover</c> shows as a <see cref="Flyout"/> on the view it is
/// attached to. The presentation node's first child is the view the modifier is attached to and
/// stays in the window; the rest is the presented content, which is moved into the dialog.
///
/// A native dismissal (Escape, light dismiss) clicks the presentation node, which Swift turns into
/// <c>isPresented = false</c>; when Swift turns a presentation off, the dialog is hidden here.
/// </summary>
public sealed partial class TepWinUIRenderer
{
    private static readonly HashSet<string> PresentationKinds = new()
    {
        "alert", "confirmationDialog", "sheet", "popover",
    };

    /// <summary>A ContentDialog can show only one at a time per window; this is the open one.</summary>
    private ContentDialog? _openDialog;

    private readonly Dictionary<ulong, PresentationState> _presentations = new();

    private sealed class PresentationState
    {
        public ContentDialog? Dialog;
        public Flyout? Flyout;
        public SheetParts? Sheet;
        /// <summary>Content elements (children after the first) last moved into the presentation.</summary>
        public List<UIElement> Content = new();
        /// <summary>Set while the renderer itself closes the dialog, so Closed doesn't report a dismissal.</summary>
        public bool ClosingFromSwift;
        /// <summary>Set when a dialog button already sent its own click, which dismisses the alert.</summary>
        public bool ClosedByButton;
        public ulong? PrimaryButton, SecondaryButton, CloseButton;
        public bool WaitingForLoad;
    }

    private static bool IsPresentationKind(string kind) => PresentationKinds.Contains(kind);

    /// <summary>Called from OnChildrenChanged: keep the base view, hold the presented content aside.</summary>
    private void SetPresentationChildren(ulong handle, Panel host, List<UIElement> childElements)
    {
        host.Children.Clear();
        if (childElements.Count > 0)
        {
            Detach(childElements[0]);
            host.Children.Add(childElements[0]);
        }
        var state = StateFor(handle);
        state.Content = childElements.Skip(1).ToList();
    }

    private PresentationState StateFor(ulong handle)
    {
        if (!_presentations.TryGetValue(handle, out var state))
        {
            state = new PresentationState();
            _presentations[handle] = state;
        }
        return state;
    }

    /// <summary>Runs after each batch: show what Swift presents, hide what it no longer does.</summary>
    private void SyncPresentations()
    {
        foreach (var handle in _presentations.Keys.ToList())
        {
            if (!_store.Nodes.TryGetValue(handle, out var gone) || !IsPresentationKind(gone.Kind))
            {
                Close(_presentations[handle]);
                _presentations.Remove(handle);
            }
        }

        foreach (var node in _store.Nodes.Values)
        {
            if (!IsPresentationKind(node.Kind)) continue;
            var state = StateFor(node.Handle);
            if (node.IsPresented)
            {
                Present(node, state);
            }
            else
            {
                Close(state);
            }
        }
    }

    private void Present(TepWinUIWidgetNode node, PresentationState state)
    {
        if (!_elements.TryGetValue(node.Handle, out var hostEl) || hostEl is not FrameworkElement host) return;
        if (host.XamlRoot is null)
        {
            // Not in the window yet (e.g. presented on first render): retry once it is.
            if (!state.WaitingForLoad)
            {
                state.WaitingForLoad = true;
                host.Loaded += OnLoaded;
            }
            return;

            void OnLoaded(object sender, RoutedEventArgs e)
            {
                host.Loaded -= OnLoaded;
                state.WaitingForLoad = false;
                SyncPresentations();
            }
        }

        if (node.Kind == "popover")
        {
            PresentPopover(node, state, host);
        }
        else
        {
            PresentDialog(node, state, host);
        }
    }

    private void PresentPopover(TepWinUIWidgetNode node, PresentationState state, FrameworkElement host)
    {
        var content = new StackPanel { Spacing = 8 };
        foreach (var child in state.Content)
        {
            Detach(child);
            content.Children.Add(child);
        }

        if (state.Flyout is { } open)
        {
            open.Content = content;
            return;
        }

        var handle = node.Handle;
        var flyout = new Flyout { Content = content };
        flyout.Closed += (_, _) =>
        {
            state.Flyout = null;
            if (!state.ClosingFromSwift)
            {
                _events.SendClick(handle); // light dismiss → isPresented = false
            }
            state.ClosingFromSwift = false;
        };
        state.Flyout = flyout;
        // Anchor on the view the modifier is attached to, like SwiftUI.
        var anchor = host is Panel { Children.Count: > 0 } p && p.Children[0] is FrameworkElement baseView ? baseView : host;
        flyout.ShowAt(anchor);
    }

    private void PresentDialog(TepWinUIWidgetNode node, PresentationState state, FrameworkElement host)
    {
        if (state.Dialog is { } open)
        {
            FillDialog(node, state, open);
            return;
        }
        if (_openDialog is not null) return; // shown when the open one closes

        var handle = node.Handle;
        var dialog = new ContentDialog
        {
            XamlRoot = host.XamlRoot,
            RequestedTheme = host.ActualTheme,
            Style = Application.Current.Resources.TryGetValue("DefaultContentDialogStyle", out var style) ? style as Style : null,
        };
        if (node.Kind == "sheet") PrepareSheetDialog(dialog);
        FillDialog(node, state, dialog);
        // An open sheet follows the window's size.
        var root = host.XamlRoot;
        void OnWindowChanged(XamlRoot sender, XamlRootChangedEventArgs args) => SyncPresentations();
        if (node.Kind == "sheet") root.Changed += OnWindowChanged;

        dialog.PrimaryButtonClick += (_, _) => ClickDialogButton(state, state.PrimaryButton);
        dialog.SecondaryButtonClick += (_, _) => ClickDialogButton(state, state.SecondaryButton);
        dialog.CloseButtonClick += (_, _) => ClickDialogButton(state, state.CloseButton);
        dialog.Closed += (_, _) =>
        {
            var reportDismissal = !state.ClosingFromSwift && !state.ClosedByButton;
            state.Dialog = null;
            state.ClosingFromSwift = false;
            state.ClosedByButton = false;
            if (_openDialog == dialog) _openDialog = null;
            root.Changed -= OnWindowChanged;
            state.Sheet?.Clear();
            state.Sheet = null;
            dialog.Content = null; // release the Tep elements for their next parent
            if (reportDismissal)
            {
                _events.SendClick(handle); // Escape → isPresented = false
            }
            // Another presentation may have been waiting for this one to close.
            dialog.DispatcherQueue.TryEnqueue(SyncPresentations);
        };

        state.Dialog = dialog;
        _openDialog = dialog;
        _ = dialog.ShowAsync();
    }

    private void ClickDialogButton(PresentationState state, ulong? button)
    {
        if (button is not ulong handle) return; // e.g. the default "OK": Closed reports the dismissal
        state.ClosedByButton = true;
        _events.SendClick(handle); // the button's action; alerts dismiss themselves after it
    }

    private void FillDialog(TepWinUIWidgetNode node, PresentationState state, ContentDialog dialog)
    {
        if (node.Kind == "sheet")
        {
            FillSheet(node, state, dialog);
            return;
        }

        // A refill reuses the previous body's views. Until the dialog is shown they report no
        // Parent, so Detach cannot free them; empty the previous body first.
        if (dialog.Content is Panel previousBody)
        {
            previousBody.Children.Clear();
        }
        var body = new StackPanel { Spacing = 12 };
        state.PrimaryButton = state.SecondaryButton = state.CloseButton = null;
        dialog.PrimaryButtonText = dialog.SecondaryButtonText = dialog.CloseButtonText = "";

        dialog.Title = node.AlertTitle;
        if (!string.IsNullOrEmpty(node.AlertMessage))
        {
            body.Children.Add(new TextBlock { Text = node.AlertMessage, TextWrapping = TextWrapping.Wrap });
        }

        // Alert actions arrive as Tep buttons (possibly inside groups), plus the message view.
        var contentHandles = _store.Nodes.TryGetValue(node.Handle, out var current)
            ? current.SafeChildren.Skip(1).ToList()
            : new List<ulong>();
        var buttons = new List<TepWinUIWidgetNode>();
        var others = new List<ulong>();
        foreach (var h in contentHandles)
        {
            CollectActions(h, node.AlertMessage, buttons, others, 0);
        }

        foreach (var h in others)
        {
            if (_elements.TryGetValue(h, out var el))
            {
                Detach(el);
                body.Children.Add(el);
            }
        }

        var cancel = buttons.FirstOrDefault(b => b.ButtonRole == "cancel");
        var actions = buttons.Where(b => b != cancel).ToList();
        if (actions.Count <= 2)
        {
            // Native dialog buttons, as a SwiftUI alert shows them.
            if (actions.Count > 0) { dialog.PrimaryButtonText = ButtonTitle(actions[0]); state.PrimaryButton = actions[0].Handle; }
            if (actions.Count > 1) { dialog.SecondaryButtonText = ButtonTitle(actions[1]); state.SecondaryButton = actions[1].Handle; }
            if (cancel is not null) { dialog.CloseButtonText = ButtonTitle(cancel); state.CloseButton = cancel.Handle; }
            else if (actions.Count == 0) dialog.CloseButtonText = "OK"; // SwiftUI's default alert action
            dialog.DefaultButton = actions.Count > 0 && actions[0].ButtonRole != "destructive"
                ? ContentDialogButton.Primary
                : ContentDialogButton.None;
        }
        else
        {
            // Many choices (typical confirmationDialog): a column of full-width buttons, Cancel below.
            foreach (var action in actions)
            {
                if (!_elements.TryGetValue(action.Handle, out var el) || el is not FrameworkElement fe) continue;
                Detach(fe);
                fe.HorizontalAlignment = HorizontalAlignment.Stretch;
                body.Children.Add(fe);
            }
            dialog.CloseButtonText = cancel is not null ? ButtonTitle(cancel) : "Cancel";
            state.CloseButton = cancel?.Handle;
        }
        dialog.Content = body;
    }

    private void CollectActions(ulong handle, string? message, List<TepWinUIWidgetNode> buttons, List<ulong> others, int depth)
    {
        if (depth > 16 || !_store.Nodes.TryGetValue(handle, out var n)) return;
        switch (n.Kind)
        {
            case "button":
                buttons.Add(n);
                break;
            case "text" when message is not null && n.Text == message:
                break; // already shown as the dialog's message
            case "group" or "vStack" or "hStack" when n.SafeChildren.Count > 0:
                foreach (var c in n.SafeChildren) CollectActions(c, message, buttons, others, depth + 1);
                break;
            default:
                others.Add(handle); // e.g. a TextField in an alert
                break;
        }
    }

    private static string ButtonTitle(TepWinUIWidgetNode button) =>
        !string.IsNullOrEmpty(button.Title) ? button.Title! : !string.IsNullOrEmpty(button.Text) ? button.Text! : "OK";

    private static void Close(PresentationState state)
    {
        if (state.Dialog is { } dialog)
        {
            state.ClosingFromSwift = true;
            dialog.Hide();
        }
        if (state.Flyout is { } flyout)
        {
            state.ClosingFromSwift = true;
            flyout.Hide();
        }
    }

    /// <summary>Removes an element from whatever it is in now, so it can be re-parented.</summary>
    private static void Detach(UIElement element)
    {
        if (element is not FrameworkElement { Parent: { } parent }) return;
        switch (parent)
        {
            case Panel panel:
                panel.Children.Remove(element);
                break;
            case ContentControl cc when cc.Content == element:
                cc.Content = null;
                break;
            case Border border when border.Child == element:
                border.Child = null;
                break;
            case Flyout flyout when flyout.Content == element:
                flyout.Content = null;
                break;
        }
    }
}
