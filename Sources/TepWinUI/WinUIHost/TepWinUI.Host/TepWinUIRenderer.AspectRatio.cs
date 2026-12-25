using Microsoft.UI.Xaml;
using TepWinUI.Core;
using Windows.Foundation;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    // Views with .aspectRatio(_, contentMode: .fit) that may take all the space they are offered
    // are laid out through a box of that ratio; _elements maps their handle to the box, which
    // holds the view with its other wrappers.
    private readonly Dictionary<ulong, TepAspectRatioBox> _ratioBoxes = new();

    /// <summary>Views whose size can be the ratio's to decide; an image fits its picture itself.</summary>
    private static readonly HashSet<string> RatioKinds = new()
    {
        "canvas", "color", "shape", "linearGradient", "radialGradient", "vStack", "hStack", "zStack", "group",
        "alert", "confirmationDialog", "sheet", "popover", "contextMenu",
    };

    private static bool WantsRatioBox(TepWinUIWidgetNode node) =>
        node.AspectRatio is > 0 && node.AspectRatioContentMode != "fill" && RatioKinds.Contains(node.Kind) &&
        node.LazyRows is null && !node.MeasuresIdealHeight;

    private void SyncRatioBox(TepWinUIWidgetNode node, bool attached)
    {
        if (!_elements.TryGetValue(node.Handle, out var element)) return;
        if (!_ratioBoxes.TryGetValue(node.Handle, out var box))
        {
            if (!WantsRatioBox(node)) return;
            box = new TepAspectRatioBox();
            _elements[node.Handle] = box;
            MoveEffects(element, box);
            if (attached) ReattachToParent(node.Handle, element);
            _ratioBoxes[node.Handle] = box;
            box.Child = element;
        }

        // The box is what the parent lays out: the frame and the padding around it move there.
        var sized = _decorations.TryGetValue(node.Handle, out var decoration) ? decoration.Wrapper : box.Child as FrameworkElement;
        if (sized is null) return;
        if (!node.PaddingInsideFrame)
        {
            box.Margin = sized.Margin;
            sized.Margin = new Thickness(0);
        }
        var room = PaddingAroundFrame(node);
        MoveSize(sized, box, FrameworkElement.WidthProperty, node.Width + room.Width);
        MoveSize(sized, box, FrameworkElement.HeightProperty, node.Height + room.Height);
        MoveSize(sized, box, FrameworkElement.MinWidthProperty, node.MinWidth + room.Width);
        MoveSize(sized, box, FrameworkElement.MaxWidthProperty, node.MaxWidth + room.Width);
        MoveSize(sized, box, FrameworkElement.MinHeightProperty, node.MinHeight + room.Height);
        MoveSize(sized, box, FrameworkElement.MaxHeightProperty, node.MaxHeight + room.Height);
        if (box.Child is FrameworkElement view)
        {
            view.HorizontalAlignment = HorizontalAlignment.Stretch;
            view.VerticalAlignment = VerticalAlignment.Stretch;
        }
    }

    /// <summary>Whether a view takes all the space it is offered depends on what is in it by now.</summary>
    private void SyncRatios()
    {
        foreach (var (handle, box) in _ratioBoxes)
        {
            if (!_store.Nodes.TryGetValue(handle, out var node)) continue;
            box.Ratio = TakesFittedSize(node, 0) ? node.AspectRatio : null;
            // A GeometryReader's alignment is that of its content.
            var isReader = node.GestureKind == "geometry";
            box.SetPosition(
                isReader ? 0.5 : Fraction(ToHorizontal(node.FrameHorizontalAlignment)),
                isReader ? 0.5 : Fraction(ToVertical(node.FrameVerticalAlignment)));
        }
    }

    /// <summary>
    /// In a drag that the app can't follow, a reader's content stays drawn for the size the app
    /// last heard of. Stretched, it would be cut off or leave a gap; with a fixed ratio it can be
    /// scaled instead.
    /// </summary>
    private void HoldRatios()
    {
        foreach (var (handle, box) in _ratioBoxes)
        {
            if (box.Held is null && box.Child is FrameworkElement view && _sentSizes.TryGetValue(handle, out var sent) && sent.Width > 0 && sent.Height > 0)
                box.Held = new Size(sent.Width + view.Margin.Left + view.Margin.Right, sent.Height + view.Margin.Top + view.Margin.Bottom);
        }
    }

    /// <summary>Lays the held views out in their boxes, which reports their new sizes.</summary>
    private void ReleaseRatios()
    {
        var held = _ratioBoxes.Values.Where(b => b.Held is not null).ToList();
        foreach (var box in held) box.Held = null;
        foreach (var box in held) box.UpdateLayout();
    }

    /// <summary>Whether the node is a view that would take all the space, held to its aspect ratio.</summary>
    private bool TakesFittedSize(TepWinUIWidgetNode node, int depth) =>
        _ratioBoxes.ContainsKey(node.Handle) && WantsRatioBox(node) &&
        (node.GestureKind == "geometry" ||
         (node.FillMaxWidth || ContentIsGreedy(node, horizontal: true, depth)) &&
         (node.FillMaxHeight || ContentIsGreedy(node, horizontal: false, depth)));

    /// <summary>frame(max…: .infinity), other than the one every GeometryReader has.</summary>
    private static bool FillsFrame(TepWinUIWidgetNode node, bool horizontal) =>
        node.GestureKind != "geometry" && (horizontal ? node.FillMaxWidth : node.FillMaxHeight);

    /// <summary>
    /// Whether a view's length depends on the length it is offered without taking all of it: one
    /// with an aspect ratio, or a container of such a view.
    /// </summary>
    private bool Fits(ulong handle, bool horizontal, int depth = 0)
    {
        if (_ratioBoxes.Count == 0 || depth > 64 || !_store.Nodes.TryGetValue(handle, out var node)) return false;
        if ((horizontal ? node.Width : node.Height) is not null || IsGreedy(handle, horizontal)) return false;
        if (TakesFittedSize(node, depth)) return true;
        if (LabelOf(node) is ulong label) return Fits(label, horizontal, depth + 1);
        if (!TransparentContainerKinds.Contains(node.Kind)) return false;
        if (node.Kind == "zStack" && node.StackSizedBy is { } sizedBy && node.SafeChildren.Count > 0)
            return Fits(sizedBy == "last" ? node.SafeChildren[^1] : node.SafeChildren[0], horizontal, depth + 1);
        return node.SafeChildren.Any(c => Fits(c, horizontal, depth + 1));
    }
}
