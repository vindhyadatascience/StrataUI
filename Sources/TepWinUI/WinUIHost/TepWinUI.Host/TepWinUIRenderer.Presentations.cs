using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Controls.Primitives;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;

namespace TepWinUI.Host;

/// <summary>
/// SwiftUI presentations: <c>.alert</c>, <c>.confirmationDialog</c> and <c>.sheet</c> show as a
/// <see cref="ContentDialog"/>; <c>.popover</c> shows as a <see cref="Flyout"/> on the view it is
/// attached to, and what a text field suggests in a <see cref="TepSuggestionsPopup"/>. The presentation node's first child is the view the modifier is attached to and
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

    /// <summary>
    /// The open dialogs, each presented from inside the one before. A window's dialog layer
    /// shows only one, so the others are in popups of their own above it.
    /// </summary>
    private readonly List<ContentDialog> _openDialogs = new();

    private readonly Dictionary<ulong, PresentationState> _presentations = new();

    private sealed class PresentationState
    {
        public ContentDialog? Dialog;
        public Flyout? Flyout;
        public TepSuggestionsPopup? Suggestions;
        public SheetParts? Sheet;
        /// <summary>What an alert's or popover's views are in. It stays while they change.</summary>
        public readonly StackPanel Body = new();
        public readonly TextBlock Message = new() { TextWrapping = TextWrapping.Wrap };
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
        // Only what differs: the attached view keeps its focus and scroll position.
        SyncPanelChildren(host, childElements.Take(1).ToList());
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
                _menuPresenters.Remove(handle);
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
        if (host.XamlRoot is null && _menuPresenters.TryGetValue(node.Handle, out var menuOwner)) host = menuOwner;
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
        // Runs after every batch while it is open: a view taken out and put back would lose the
        // keyboard focus in the middle of a word.
        state.Body.Spacing = 8;
        SyncPanelChildren(state.Body, state.Content);
        if (state.Suggestions is not null) state.Suggestions.Update();
        if (state.Flyout is not null || state.Suggestions is not null) return;

        var handle = node.Handle;
        // Anchor on the view the modifier is attached to, like SwiftUI.
        var anchor = host is Panel { Children.Count: > 0 } p && p.Children[0] is FrameworkElement baseView ? baseView : host;
        if (node.TextFieldStyle == "suggestions")
        {
            state.Suggestions = new TepSuggestionsPopup(anchor, state.Body, () => _events.SendClick(handle), field =>
            {
                if (_elements.FirstOrDefault(e => ReferenceEquals(e.Value, field)) is { Value: not null } left) _events.SendFocusChanged(left.Key, false);
            });
            return;
        }
        var flyout = new Flyout { Content = state.Body };
        flyout.Closed += (_, _) =>
        {
            state.Flyout = null;
            state.Body.Children.Clear(); // release the Tep elements for their next parent
            flyout.Content = null;
            if (!state.ClosingFromSwift)
            {
                _events.SendClick(handle); // light dismiss → isPresented = false
            }
            state.ClosingFromSwift = false;
        };
        state.Flyout = flyout;
        flyout.ShowAt(anchor);
    }

    private void PresentDialog(TepWinUIWidgetNode node, PresentationState state, FrameworkElement host)
    {
        if (state.Dialog is { } open)
        {
            FillDialog(node, state, open);
            return;
        }
        // From inside the topmost dialog it shows above it; from elsewhere, when that one closes.
        var nested = _openDialogs.Count > 0;
        if (nested && !IsInside(host, _openDialogs[^1])) return;

        var handle = node.Handle;
        var dialog = new ContentDialog
        {
            XamlRoot = host.XamlRoot,
            RequestedTheme = host.ActualTheme,
            Style = Application.Current.Resources.TryGetValue("DefaultContentDialogStyle", out var style) ? style as Style : null,
        };
        if (node.Kind == "sheet") PrepareSheetDialog(dialog);
        FillDialog(node, state, dialog);
        // An open sheet, and the layer of a nested dialog, follow the window's size.
        var root = host.XamlRoot;
        var layer = nested ? new Popup { XamlRoot = root } : null;
        void OnWindowChanged(XamlRoot sender, XamlRootChangedEventArgs args)
        {
            if (layer is not null) FillWindow(layer, root);
            SyncPresentations();
        }
        root.Changed += OnWindowChanged;

        dialog.PrimaryButtonClick += (_, _) => ClickDialogButton(state, state.PrimaryButton);
        dialog.SecondaryButtonClick += (_, _) => ClickDialogButton(state, state.SecondaryButton);
        dialog.CloseButtonClick += (_, _) => ClickDialogButton(state, state.CloseButton);
        dialog.Closed += (_, _) =>
        {
            var reportDismissal = !state.ClosingFromSwift && !state.ClosedByButton;
            state.Dialog = null;
            state.ClosingFromSwift = false;
            state.ClosedByButton = false;
            _openDialogs.Remove(dialog);
            root.Changed -= OnWindowChanged;
            state.Sheet?.Clear();
            state.Sheet = null;
            state.Body.Children.Clear();
            dialog.Content = null; // release the Tep elements for their next parent
            if (layer is not null)
            {
                ((Panel)layer.Child).Children.Clear();
                layer.IsOpen = false;
            }
            if (reportDismissal)
            {
                _events.SendClick(handle); // Escape → isPresented = false
            }
            // Another presentation may have been waiting for this one to close.
            dialog.DispatcherQueue.TryEnqueue(SyncPresentations);
        };

        state.Dialog = dialog;
        _openDialogs.Add(dialog);
        if (layer is null)
        {
            _ = dialog.ShowAsync();
            return;
        }
        // A dialog shown in place draws no smoke of its own: the layer dims the dialog below it.
        var surface = new Grid
        {
            TabFocusNavigation = KeyboardNavigationMode.Cycle,
            RequestedTheme = host.ActualTheme,
            Background = ThemeBrush("SmokeFillColorDefaultBrush"),
        };
        surface.Children.Add(dialog);
        layer.Child = surface;
        FillWindow(layer, root);
        layer.IsOpen = true;
        _ = dialog.ShowAsync(ContentDialogPlacement.InPlace);
    }

    private static void FillWindow(Popup layer, XamlRoot root)
    {
        if (layer.Child is not FrameworkElement surface) return;
        surface.Width = root.Size.Width;
        surface.Height = root.Size.Height;
    }

    private static bool IsInside(DependencyObject element, ContentDialog dialog)
    {
        // Content is what the renderer put in the dialog; its template is around that.
        for (DependencyObject? at = element; at is not null; at = VisualTreeHelper.GetParent(at))
        {
            if (ReferenceEquals(at, dialog.Content) || ReferenceEquals(at, dialog)) return true;
        }
        return false;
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

        state.Body.Spacing = 12;
        var body = new List<UIElement>();
        state.PrimaryButton = state.SecondaryButton = state.CloseButton = null;
        string primary = "", secondary = "", close = "";

        SetDialogTitle(dialog, node);
        if (!string.IsNullOrEmpty(node.AlertMessage))
        {
            state.Message.Text = node.AlertMessage;
            body.Add(state.Message);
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
            if (_elements.TryGetValue(h, out var el)) body.Add(el);
        }

        var cancel = buttons.FirstOrDefault(b => b.ButtonRole == "cancel");
        var actions = buttons.Where(b => b != cancel).ToList();
        if (actions.Count <= 2 && FitDialogButtons(cancel is null ? actions : actions.Append(cancel), dialog.XamlRoot))
        {
            // Native dialog buttons, as a SwiftUI alert shows them.
            if (actions.Count > 0) { primary = ButtonTitle(actions[0]); state.PrimaryButton = actions[0].Handle; }
            if (actions.Count > 1) { secondary = ButtonTitle(actions[1]); state.SecondaryButton = actions[1].Handle; }
            if (cancel is not null) { close = ButtonTitle(cancel); state.CloseButton = cancel.Handle; }
            else if (actions.Count == 0) close = "OK"; // SwiftUI's default alert action
            dialog.DefaultButton = actions.Count > 0 && actions[0].ButtonRole != "destructive"
                ? ContentDialogButton.Primary
                : ContentDialogButton.None;
        }
        else
        {
            // Many choices (typical confirmationDialog), or a title too long for a dialog's own
            // buttons, which would cut it off: a column of full-width buttons, Cancel below.
            foreach (var action in actions)
            {
                if (!_elements.TryGetValue(action.Handle, out var el) || el is not FrameworkElement fe) continue;
                fe.HorizontalAlignment = HorizontalAlignment.Stretch;
                body.Add(fe);
            }
            close = cancel is not null ? ButtonTitle(cancel) : "Cancel";
            state.CloseButton = cancel?.Handle;
        }
        dialog.PrimaryButtonText = primary;
        dialog.SecondaryButtonText = secondary;
        dialog.CloseButtonText = close;
        SyncPanelChildren(state.Body, body);
        if (!ReferenceEquals(dialog.Content, state.Body)) dialog.Content = state.Body;
    }

    /// <summary>The title, beside the symbol of <c>.dialogIcon</c> or <c>.dialogSeverity(.critical)</c>.</summary>
    private static void SetDialogTitle(ContentDialog dialog, TepWinUIWidgetNode node)
    {
        if (string.IsNullOrEmpty(node.FluentIcon) && string.IsNullOrEmpty(node.FluentGlyph))
        {
            dialog.Title = node.AlertTitle;
            dialog.ClearValue(AutomationProperties.NameProperty);
            return;
        }
        if (dialog.Title is not Grid { Children: [FontIcon icon, TextBlock title] } row)
        {
            icon = new FontIcon { FontSize = 20, VerticalAlignment = VerticalAlignment.Top, Margin = new Thickness(0, 4, 0, 0) };
            AutomationProperties.SetAccessibilityView(icon, Microsoft.UI.Xaml.Automation.Peers.AccessibilityView.Raw);
            title = new TextBlock { TextWrapping = TextWrapping.Wrap };
            Grid.SetColumn(title, 1);
            row = new Grid
            {
                ColumnSpacing = 12,
                ColumnDefinitions = { new ColumnDefinition { Width = GridLength.Auto }, new ColumnDefinition() },
                Children = { icon, title },
            };
            dialog.Title = row;
        }
        SetSymbol(icon, node.FluentIcon, node.FluentGlyph);
        title.Text = node.AlertTitle ?? string.Empty;
        AutomationProperties.SetName(dialog, title.Text); // only a title that is a string names the dialog
    }

    /// <summary>Whether every title fits: a dialog's own buttons share its width equally and never wrap.</summary>
    private static bool FitDialogButtons(IEnumerable<TepWinUIWidgetNode> buttons, XamlRoot? root)
    {
        const double widest = 548, edges = 48, gap = 8, padding = 26; // ContentDialog's and Button's own
        var titles = buttons.Select(ButtonTitle).ToList();
        if (titles.Count == 0) return true;
        var width = Math.Min(widest, root?.Size.Width ?? widest) - edges;
        var room = (width - gap * (titles.Count - 1)) / titles.Count - padding;
        return titles.All(title =>
        {
            var text = new TextBlock { Text = title };
            text.Measure(new Windows.Foundation.Size(double.PositiveInfinity, double.PositiveInfinity));
            return text.DesiredSize.Width <= room;
        });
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

    /// <summary>A text field that gets the focus back from its suggestions; for the app it never lost it.</summary>
    private Control? _refocused;

    private void TellFieldFocus(ulong handle, Control field, bool isFocused)
    {
        if (_isApplyingProperties) return;
        if (isFocused && ReferenceEquals(_refocused, field))
        {
            _refocused = null;
            return;
        }
        // In its suggestions the person is still busy with the field.
        if (!isFocused && _presentations.Values.Any(p => p.Suggestions is { HasFocus: true })) return;
        _events.SendFocusChanged(handle, isFocused);
    }

    private void Close(PresentationState state)
    {
        if (state.Suggestions is { } suggestions)
        {
            state.Suggestions = null;
            _refocused = suggestions.Close();
            state.Body.Children.Clear(); // release the Tep elements for their next parent
            if (_refocused is { } field && !field.Focus(FocusState.Programmatic)) _refocused = null;
        }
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
