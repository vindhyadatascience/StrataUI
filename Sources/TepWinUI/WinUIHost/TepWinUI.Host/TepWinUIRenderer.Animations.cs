using System.Globalization;
using System.Numerics;
using Microsoft.UI.Composition;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Hosting;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;
using Windows.ApplicationModel.DataTransfer;

namespace TepWinUI.Host;

// withAnimation / .animation(_:value:) / .transition and .draggable / .dropDestination
// (strata-637.9). Cases in docs/conformance/animation.md.
public sealed partial class TepWinUIRenderer
{
    private readonly List<UIElement> _pendingShowClears = new();
    private int _batchAnimationGeneration;

    /// <summary>SwiftUI's default animation is about 0.35 s; parameterized ones carry their duration.</summary>
    internal static TimeSpan AnimationDuration(string? name)
    {
        if (string.IsNullOrEmpty(name)) return TimeSpan.Zero;
        var open = name.IndexOf('(');
        if (open > 0 && name.EndsWith(')'))
        {
            var first = name[(open + 1)..^1].Split(',')[0];
            if (double.TryParse(first, NumberStyles.Float, CultureInfo.InvariantCulture, out var seconds) && seconds > 0)
                return TimeSpan.FromSeconds(Math.Min(seconds, 5));
        }
        return name.StartsWith("spring") || name.StartsWith("bouncy") ? TimeSpan.FromSeconds(0.5) : TimeSpan.FromSeconds(0.35);
    }

    private string? EffectiveAnimation(TepWinUIWidgetNode node) =>
        node.AnimationName
        ?? _store.BatchAnimationName
        ?? (string.IsNullOrEmpty(node.MatchedGeometryID) ? null : "easeInOut");

    /// <summary>
    /// Before a node's properties change: under an animation (its own .animation or the batch's
    /// withAnimation), an opacity change runs as a Storyboard over its duration. (XAML property
    /// transitions such as OpacityTransition can't share an element with the composition
    /// animations below, so they aren't used.)
    /// </summary>
    private void PrepareAnimatedChange(TepWinUIWidgetNode node, UIElement element)
    {
        if (EffectiveAnimation(node) is not { } name || Math.Abs(element.Opacity - node.Opacity) < 0.001) return;
        var fade = new Microsoft.UI.Xaml.Media.Animation.DoubleAnimation
        {
            From = element.Opacity,
            To = node.Opacity,
            Duration = AnimationDuration(name),
            EasingFunction = new Microsoft.UI.Xaml.Media.Animation.CubicEase { EasingMode = Microsoft.UI.Xaml.Media.Animation.EasingMode.EaseInOut },
            // The local value (set right after this) shows once it ends.
            FillBehavior = Microsoft.UI.Xaml.Media.Animation.FillBehavior.Stop,
        };
        Microsoft.UI.Xaml.Media.Animation.Storyboard.SetTarget(fade, element);
        Microsoft.UI.Xaml.Media.Animation.Storyboard.SetTargetProperty(fade, "Opacity");
        var storyboard = new Microsoft.UI.Xaml.Media.Animation.Storyboard();
        storyboard.Children.Add(fade);
        storyboard.Begin();
    }

    /// <summary>
    /// An animated batch may remove views with a .transition: give them their hide animation
    /// before the removals land (XAML keeps a removed element drawing until it finishes).
    /// </summary>
    private void OnBatchStarting()
    {
        if (_store.BatchAnimationName is not { } name) return;
        foreach (var node in _store.Nodes.Values)
        {
            if (!HasTransition(node) || !_elements.TryGetValue(node.Handle, out var element)) continue;
            ElementCompositionPreview.SetImplicitHideAnimation(element, TransitionAnimation(element, node.TransitionName!, AnimationDuration(name), show: false));
        }
    }

    private static bool HasTransition(TepWinUIWidgetNode node) => node.TransitionName is { } t && t != "identity";

    /// <summary>A view with a .transition inserted under an animation plays its show animation.</summary>
    private void PrepareInsertionTransition(TepWinUIWidgetNode node)
    {
        if (!HasTransition(node) || EffectiveAnimation(node) is not { } name || !_elements.TryGetValue(node.Handle, out var element)) return;
        ElementCompositionPreview.SetImplicitShowAnimation(element, TransitionAnimation(element, node.TransitionName!, AnimationDuration(name), show: true));
        _pendingShowClears.Add(element);
    }

    /// <summary>
    /// After an animated batch's mutations, before layout: views that move or resize because of
    /// it slide to their new place. Batch-scoped animations are removed once they have run, so
    /// later unanimated changes snap as in SwiftUI.
    /// </summary>
    private void FinishAnimatedBatch()
    {
        var batchAnimation = _store.BatchAnimationName;
        var survivors = _elements.Values.ToList();
        if (batchAnimation is not null)
        {
            var duration = AnimationDuration(batchAnimation);
            foreach (var element in survivors)
            {
                var visual = ElementCompositionPreview.GetElementVisual(element);
                var offset = visual.Compositor.CreateVector3KeyFrameAnimation();
                offset.Target = "Offset";
                offset.InsertExpressionKeyFrame(1f, "this.FinalValue");
                offset.Duration = duration;
                var implicitAnimations = visual.Compositor.CreateImplicitAnimationCollection();
                implicitAnimations["Offset"] = offset;
                visual.ImplicitAnimations = implicitAnimations;
                // Survivors keep no hide animation (it was only for the views this batch removed).
                ElementCompositionPreview.SetImplicitHideAnimation(element, null);
            }
        }
        var shows = _pendingShowClears.ToList();
        _pendingShowClears.Clear();
        if (batchAnimation is null && shows.Count == 0) return;

        var generation = ++_batchAnimationGeneration;
        var wait = AnimationDuration(batchAnimation ?? "default") + TimeSpan.FromMilliseconds(150);
        var queue = Microsoft.UI.Dispatching.DispatcherQueue.GetForCurrentThread();
        _ = Task.Delay(wait).ContinueWith(_ => queue?.TryEnqueue(() =>
        {
            foreach (var element in shows) ElementCompositionPreview.SetImplicitShowAnimation(element, null);
            if (batchAnimation is null || generation != _batchAnimationGeneration) return; // a newer animated batch owns them
            foreach (var element in survivors)
            {
                var own = _elements.FirstOrDefault(kv => ReferenceEquals(kv.Value, element)).Key;
                if (_store.Nodes.TryGetValue(own, out var node) && node.AnimationName is not null) continue;
                ElementCompositionPreview.GetElementVisual(element).ImplicitAnimations = null;
            }
        }));
    }

    /// <summary>
    /// .transition: opacity fades, scale grows from / shrinks to the center, slide comes in from
    /// the leading edge and leaves toward the trailing edge (each with a fade).
    /// </summary>
    private static ICompositionAnimationBase TransitionAnimation(UIElement element, string transition, TimeSpan duration, bool show)
    {
        var compositor = ElementCompositionPreview.GetElementVisual(element).Compositor;
        var group = compositor.CreateAnimationGroup();
        var fade = compositor.CreateScalarKeyFrameAnimation();
        fade.Target = "Opacity";
        fade.InsertKeyFrame(0f, show ? 0f : 1f);
        fade.InsertKeyFrame(1f, show ? 1f : 0f);
        fade.Duration = duration;
        group.Add(fade);
        switch (transition)
        {
            case "scale":
            {
                var center = compositor.CreateExpressionAnimation("Vector3(this.Target.Size.X / 2, this.Target.Size.Y / 2, 0)");
                center.Target = "CenterPoint";
                group.Add(center);
                var scale = compositor.CreateVector3KeyFrameAnimation();
                scale.Target = "Scale";
                scale.InsertKeyFrame(0f, show ? new Vector3(0.01f, 0.01f, 1) : Vector3.One);
                scale.InsertKeyFrame(1f, show ? Vector3.One : new Vector3(0.01f, 0.01f, 1));
                scale.Duration = duration;
                group.Add(scale);
                break;
            }
            case "slide":
            {
                ElementCompositionPreview.SetIsTranslationEnabled(element, true);
                var slide = compositor.CreateScalarKeyFrameAnimation();
                slide.Target = "Translation.X";
                slide.InsertExpressionKeyFrame(0f, show ? "-this.Target.Size.X" : "0");
                slide.InsertExpressionKeyFrame(1f, show ? "0" : "this.Target.Size.X");
                slide.Duration = duration;
                group.Add(slide);
                break;
            }
        }
        return group;
    }

    /// <summary>Keeps surviving children in place and changes only what differs (insert/remove).</summary>
    private static void SyncPanelChildren(Panel panel, IReadOnlyList<UIElement> desired)
    {
        var keep = new HashSet<UIElement>(desired);
        for (var i = panel.Children.Count - 1; i >= 0; i--)
        {
            if (!keep.Contains(panel.Children[i])) panel.Children.RemoveAt(i);
        }
        for (var i = 0; i < desired.Count; i++)
        {
            var element = desired[i];
            if (i < panel.Children.Count && ReferenceEquals(panel.Children[i], element)) continue;
            var at = panel.Children.IndexOf(element);
            if (at >= 0) panel.Children.RemoveAt(at);
            else DetachFromParent(element);
            panel.Children.Insert(i, element);
        }
    }

    private static void DetachFromParent(UIElement element)
    {
        switch ((element as FrameworkElement)?.Parent)
        {
            case Panel p: p.Children.Remove(element); break;
            case Border b when ReferenceEquals(b.Child, element): b.Child = null; break;
            case ContentControl c when ReferenceEquals(c.Content, element): c.Content = null; break;
        }
    }

    // ---- Drag and drop ----------------------------------------------------------------------

    private readonly HashSet<UIElement> _dragSources = new();
    private readonly HashSet<UIElement> _dropTargets = new();

    /// <summary>
    /// .draggable(payload): the view can be dragged out, carrying its text. .dropDestination:
    /// the view accepts text, links and files; isTargeted follows the drag in and out, and the
    /// dropped items reach the action.
    /// </summary>
    private void SyncDragAndDrop(TepWinUIWidgetNode node, FrameworkElement element)
    {
        var handle = node.Handle;
        element.CanDrag = node.DragPayload is not null;
        if (node.DragPayload is not null && _dragSources.Add(element))
        {
            DragByButtons(element);
            element.DragStarting += async (_, args) =>
            {
                if (_store.Nodes.TryGetValue(handle, out var n) && n.DragPayload is { } payload)
                {
                    var from = args.GetPosition(element);
                    if (_events.BeginDrag(payload, from.X, from.Y) is not { } text)
                    {
                        args.Cancel = true;
                        return;
                    }
                    args.Data.SetText(text);
                    args.Data.RequestedOperation = n.IsMovable ? DataPackageOperation.Copy | DataPackageOperation.Move : DataPackageOperation.Copy;
                    if (_events.DragPreviewSession() is var session and not 0) await ShowDragPreviewAsync(element, session, args);
                }
            };
            element.DropCompleted += (_, args) => _events.EndDrag(args.DropResult != DataPackageOperation.None);
        }

        // AllowDrop is inherited: views inside a drop destination (its label) take drops for it,
        // so only drop destinations set it.
        if (node.AcceptsDrop) element.AllowDrop = true;
        else if (_dropTargets.Remove(element) || element.ReadLocalValue(UIElement.AllowDropProperty) != DependencyProperty.UnsetValue)
            element.ClearValue(UIElement.AllowDropProperty);
        if (!node.AcceptsDrop) return;
        // Hit testing needs a background; a transparent one changes nothing visible. An update can have taken it away.
        switch (element)
        {
            case Panel { Background: null } panel: panel.Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent); break;
            case Border { Background: null } border: border.Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent); break;
        }
        if (!_dropTargets.Add(element)) return;
        // The mouse pointer says that a row of a list is moved, and everything else copied.
        DataPackageOperation Accept(DragEventArgs args) => args.AcceptedOperation =
            _events.DropIsRefused ? DataPackageOperation.None
            : _store.Nodes.TryGetValue(handle, out var n) && n.IsMovable && args.AllowedOperations.HasFlag(DataPackageOperation.Move)
                ? DataPackageOperation.Move : DataPackageOperation.Copy;
        Windows.Foundation.Point over = default;
        element.DragEnter += (_, args) =>
        {
            over = args.GetPosition(element);
            _events.SendPointerMoved(handle, over.X, over.Y);
            ShowDropPlace(element, handle, Accept(args), over.Y);
        };
        element.DragOver += (_, args) =>
        {
            // It comes again and again while the pointer rests.
            var at = args.GetPosition(element);
            if (at != over) _events.SendDropMoved(handle, at.X, at.Y);
            over = at;
            ShowDropPlace(element, handle, Accept(args), at.Y);
        };
        element.DragLeave += (_, _) =>
        {
            HideDropPlace(element);
            _events.SendHoverChanged(handle, false);
        };
        element.Drop += async (_, args) =>
        {
            HideDropPlace(element);
            var at = args.GetPosition(element);
            var deferral = args.GetDeferral();
            try
            {
                var items = new List<string>();
                var data = args.DataView;
                if (data.Contains(StandardDataFormats.StorageItems))
                    items.AddRange((await data.GetStorageItemsAsync()).Select(i => i.Path));
                if (data.Contains(StandardDataFormats.WebLink))
                    items.Add((await data.GetWebLinkAsync()).AbsoluteUri);
                if (data.Contains(StandardDataFormats.Text) && items.Count == 0)
                    items.Add(await data.GetTextAsync());
                DeliverDrop(handle, items, at.X, at.Y);
            }
            finally
            {
                deferral.Complete();
            }
        };
    }

    /// <summary>
    /// A button takes the mouse when it is pressed, and WinUI then starts no drag. It starts here once
    /// the mouse has moved far enough, and the button is not clicked.
    /// </summary>
    private static void DragByButtons(FrameworkElement element)
    {
        Windows.Foundation.Point? pressed = null;
        element.AddHandler(UIElement.PointerPressedEvent, new Microsoft.UI.Xaml.Input.PointerEventHandler((_, e) =>
        {
            pressed = null;
            var point = e.GetCurrentPoint(element);
            if (!element.CanDrag || e.Pointer.PointerDeviceType == Microsoft.UI.Input.PointerDeviceType.Touch || !point.Properties.IsLeftButtonPressed) return;
            for (var at = e.OriginalSource as DependencyObject; at is not null; at = VisualTreeHelper.GetParent(at))
            {
                if (at is Microsoft.UI.Xaml.Controls.Primitives.ButtonBase) pressed = point.Position;
                if (ReferenceEquals(at, element)) break;
            }
        }), handledEventsToo: true);
        element.AddHandler(UIElement.PointerMovedEvent, new Microsoft.UI.Xaml.Input.PointerEventHandler((_, e) =>
        {
            if (pressed is not { } from) return;
            var point = e.GetCurrentPoint(element);
            if (!point.Properties.IsLeftButtonPressed) { pressed = null; return; }
            if (Math.Abs(point.Position.X - from.X) < 4 && Math.Abs(point.Position.Y - from.Y) < 4) return;
            pressed = null;
            for (var at = e.OriginalSource as DependencyObject; at is not null; at = VisualTreeHelper.GetParent(at))
            {
                (at as UIElement)?.ReleasePointerCaptures();
                if (ReferenceEquals(at, element)) break;
            }
            _ = element.StartDragAsync(point);
        }), handledEventsToo: true);
        element.AddHandler(UIElement.PointerReleasedEvent, new Microsoft.UI.Xaml.Input.PointerEventHandler((_, _) => pressed = null), handledEventsToo: true);
    }

    private readonly Dictionary<ulong, FrameworkElement> _draggedRows = new();

    private static bool IsDraggedAsRow(TepWinUIWidgetNode node) => node.IsMovable || node.RowDrop is not null;

    /// <summary>A row with a frame is a box around its content, and takes part with all of it.</summary>
    private void SyncRowDrags(TepWinUIWidgetNode node)
    {
        if (node.ListRowIndex is not null || !_elements.TryGetValue(node.Handle, out var element) || element is not FrameworkElement row) return;
        _draggedRows.TryGetValue(node.Handle, out var was);
        if (!IsDraggedAsRow(node) && was is null) return;
        if (was is not null && !ReferenceEquals(was, row))
        {
            was.CanDrag = false;
            was.ClearValue(UIElement.AllowDropProperty);
        }
        _draggedRows[node.Handle] = row;
        SyncDragAndDrop(node, row);
    }

    private enum DropPlace { None, On, Before, After }

    private readonly Dictionary<FrameworkElement, DropPlace> _dropPlaces = new();

    /// <summary>Whether what is dropped here goes after the row: on its lower half.</summary>
    private static bool IsAfter(FrameworkElement row, double y) => y > row.ActualHeight / 2;

    /// <summary>A row that is moved takes the place of the one with the outline; anything else goes where the line is.</summary>
    private void ShowDropPlace(FrameworkElement element, ulong handle, DataPackageOperation accepted, double y)
    {
        var kind = _store.Nodes.GetValueOrDefault(handle)?.RowDrop;
        var place = accepted == DataPackageOperation.None ? DropPlace.None
            : accepted == DataPackageOperation.Move || kind == "on" ? DropPlace.On
            : kind != "between" ? DropPlace.None : IsAfter(element, y) ? DropPlace.After : DropPlace.Before;
        if (_dropPlaces.GetValueOrDefault(element) == place) return;
        if (place == DropPlace.None)
        {
            HideDropPlace(element);
            return;
        }
        _dropPlaces[element] = place;
        if (place == DropPlace.On) Outline(element);
        else InsertionLine(element, atEnd: place == DropPlace.After);
    }

    private void HideDropPlace(FrameworkElement element)
    {
        if (_dropPlaces.Remove(element)) ElementCompositionPreview.SetElementChildVisual(element, null);
    }

    private static Windows.UI.Color DropColor => (ThemeBrush("AccentFillColorDefaultBrush") as SolidColorBrush)?.Color ?? Microsoft.UI.Colors.Gray;

    private static void InsertionLine(FrameworkElement element, bool atEnd)
    {
        var compositor = ElementCompositionPreview.GetElementVisual(element).Compositor;
        var line = compositor.CreateSpriteVisual();
        line.Brush = compositor.CreateColorBrush(DropColor);
        line.Size = new Vector2((float)element.ActualWidth, 2);
        line.Offset = new Vector3(0, atEnd ? (float)Math.Max(0, element.ActualHeight - 2) : 0, 0);
        ElementCompositionPreview.SetElementChildVisual(element, line);
    }

    /// <summary>Over the view, so that nothing changes its place.</summary>
    private static void Outline(FrameworkElement element)
    {
        var compositor = ElementCompositionPreview.GetElementVisual(element).Compositor;
        var frame = compositor.CreateRoundedRectangleGeometry();
        frame.Offset = new Vector2(1);
        frame.Size = new Vector2((float)Math.Max(0, element.ActualWidth - 2), (float)Math.Max(0, element.ActualHeight - 2));
        frame.CornerRadius = new Vector2(4);
        var line = compositor.CreateSpriteShape(frame);
        line.StrokeThickness = 2;
        line.StrokeBrush = compositor.CreateColorBrush(DropColor);
        var outline = compositor.CreateShapeVisual();
        outline.Size = element.ActualSize;
        outline.Shapes.Add(line);
        ElementCompositionPreview.SetElementChildVisual(element, outline);
    }

    /// <summary>Hands dropped items to the view's .dropDestination action and ends its targeting.</summary>
    public void DeliverDrop(ulong handle, IReadOnlyList<string> items, double x = 0, double y = 0)
    {
        // The app says from the row's height whether it goes before or after.
        if (_store.Nodes.GetValueOrDefault(handle)?.RowDrop is not null
            && (_listRows.GetValueOrDefault(handle) ?? _elements.GetValueOrDefault(handle)) is FrameworkElement row)
            _events.SendLayoutChanged([(handle, row.ActualWidth, row.ActualHeight)], []);
        _events.SendDrop(handle, items, x, y);
        _events.SendHoverChanged(handle, false);
    }

    /// <summary>Whether the view can be dragged, for tests.</summary>
    internal bool HasDragPayload(ulong handle) => _store.Nodes.GetValueOrDefault(handle)?.DragPayload is not null;

    /// <summary>For a row that takes drops: "between" or "on".</summary>
    public string? DropsOnRow(ulong handle) => _store.Nodes.GetValueOrDefault(handle)?.RowDrop;

    /// <summary>The handle of the node whose element (or content element) this is, if any.</summary>
    public ulong? HandleOf(UIElement element)
    {
        foreach (var (handle, el) in _elements)
        {
            if (ReferenceEquals(el, element) || ReferenceEquals(ContentElementOf(handle, el), element)) return handle;
        }
        return null;
    }
}
