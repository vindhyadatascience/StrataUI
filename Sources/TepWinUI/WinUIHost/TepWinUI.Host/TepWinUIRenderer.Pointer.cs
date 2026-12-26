using Microsoft.UI.Input;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using Windows.Foundation;
using Windows.System;

namespace TepWinUI.Host;

/// <summary><c>onSecondaryDrag</c> and <c>onScrollWheel</c>.</summary>
public sealed partial class TepWinUIRenderer
{
    /// <summary>
    /// A drag with the right or middle button, or a pen's barrel button. A press that doesn't move
    /// as far as the view's minimum distance is left to the context menu.
    /// </summary>
    private Grid CreateSecondaryDragHost(ulong handle)
    {
        var host = new Grid { Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent) };
        uint? pointer = null;
        var isDragging = false;
        var justDragged = false;
        var (start, last) = (new Point(), new Point());
        var (button, kind) = ("secondary", "mouse");

        void Report(string phase)
        {
            if (!_isApplyingProperties) _events.SendDrag(handle, phase, start.X, start.Y, last.X, last.Y, button, kind);
        }
        void Finish(string phase)
        {
            var dragged = isDragging;
            (pointer, isDragging) = (null, false);
            if (dragged) Report(phase);
        }

        // Also for a press that a control in it has handled.
        host.AddHandler(UIElement.PointerPressedEvent, new PointerEventHandler((_, e) =>
        {
            justDragged = false;
            var at = e.GetCurrentPoint(host);
            var isMiddle = at.Properties.IsMiddleButtonPressed;
            if (pointer is not null || !(isMiddle || at.Properties.IsRightButtonPressed || at.Properties.IsBarrelButtonPressed)) return;
            pointer = e.Pointer.PointerId;
            start = last = at.Position;
            button = isMiddle ? "tertiary" : "secondary";
            kind = PointerKindName(at);
        }), handledEventsToo: true);
        host.AddHandler(UIElement.PointerMovedEvent, new PointerEventHandler((_, e) =>
        {
            if (pointer != e.Pointer.PointerId) return;
            var at = e.GetCurrentPoint(host).Position;
            if (at == last) return;
            last = at;
            if (!isDragging)
            {
                var least = _store.Nodes.TryGetValue(handle, out var node) ? node.DoubleValue : 0;
                if (Math.Sqrt(Math.Pow(last.X - start.X, 2) + Math.Pow(last.Y - start.Y, 2)) < least) return;
                isDragging = justDragged = true;
                host.CapturePointer(e.Pointer);
            }
            e.Handled = true;
            Report("changed");
        }), handledEventsToo: true);
        host.AddHandler(UIElement.PointerReleasedEvent, new PointerEventHandler((_, e) =>
        {
            if (pointer != e.Pointer.PointerId) return;
            if (isDragging) last = e.GetCurrentPoint(host).Position;
            Finish("ended");
            host.ReleasePointerCapture(e.Pointer);
        }), handledEventsToo: true);
        void Lost(object sender, PointerRoutedEventArgs e)
        {
            if (pointer == e.Pointer.PointerId) Finish("cancelled");
        }
        host.PointerCaptureLost += Lost;
        host.PointerCanceled += Lost;
        // The end of a drag is no right click.
        host.RightTapped += (_, e) => e.Handled |= justDragged;
        host.ContextRequested += (_, e) => e.Handled |= justDragged;
        return host;
    }

    /// <summary>
    /// A drag that goes on as one of the window. It must not be a manipulation, nor capture the mouse: Windows
    /// would wait for that to end and then move nothing.
    /// </summary>
    private Grid CreateWindowDragHost(ulong handle)
    {
        var host = new Grid { Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent) };
        Point? pressed = null;
        host.PointerPressed += (_, e) =>
        {
            var at = e.GetCurrentPoint(host);
            pressed = at.Properties.IsLeftButtonPressed ? at.Position : null;
        };
        host.PointerReleased += (_, _) => pressed = null;
        void Moved(object sender, PointerRoutedEventArgs e)
        {
            if (pressed is not { } start || _isApplyingProperties) return;
            var at = e.GetCurrentPoint(host);
            if (!at.Properties.IsLeftButtonPressed) { pressed = null; return; }
            var least = _store.Nodes.TryGetValue(handle, out var node) ? node.DoubleValue : 0;
            if (Math.Sqrt(Math.Pow(at.Position.X - start.X, 2) + Math.Pow(at.Position.Y - start.Y, 2)) < least) return;
            // The app asks for the window to move with the first, and hears no more of this drag.
            pressed = null;
            _events.SendDrag(handle, "changed", start.X, start.Y, at.Position.X, at.Position.Y);
            _events.SendDrag(handle, "ended", start.X, start.Y, at.Position.X, at.Position.Y);
        }
        host.PointerMoved += Moved;
        host.PointerExited += Moved; // a quick mouse is out of a small view at once
        return host;
    }

    /// <summary>The wheel, in notches: down and to the right are positive. With Shift or Ctrl it is left alone.</summary>
    private Grid CreateScrollWheelHost(ulong handle)
    {
        var host = new Grid { Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent) };
        host.PointerWheelChanged += (_, e) =>
        {
            if ((e.KeyModifiers & (VirtualKeyModifiers.Shift | VirtualKeyModifiers.Control)) != 0 || _isApplyingProperties) return;
            var at = e.GetCurrentPoint(host);
            var notches = at.Properties.MouseWheelDelta / 120.0;
            if (notches == 0) return;
            var (x, y) = at.Properties.IsHorizontalMouseWheel ? (notches, 0.0) : (0.0, -notches);
            _events.SendScrollWheel(handle, x, y, at.Position.X, at.Position.Y);
            e.Handled = true;
        };
        return host;
    }

    private static string PointerKindName(PointerPoint at) => at.PointerDeviceType switch
    {
        PointerDeviceType.Touch => "touch",
        PointerDeviceType.Pen => at.Properties.IsEraser ? "eraser" : "stylus",
        _ => "mouse",
    };
}
