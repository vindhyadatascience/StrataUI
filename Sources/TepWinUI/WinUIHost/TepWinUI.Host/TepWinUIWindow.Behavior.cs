using System.Runtime.InteropServices;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Windowing;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>What the window's scene and the views in it say about the window.</summary>
public sealed partial class TepWinUIWindow
{
    private TepWinUIWindowState _state = new();
    private readonly List<TepWinUIWindow> _owned = new();
    private TepWinUIWindow? _owner;

    private nint Handle => WinRT.Interop.WindowNative.GetWindowHandle(this);

    /// <summary>Whether the person can close the window. The app always can.</summary>
    internal bool LetsPersonClose => _state.CanClose;

    internal void Apply(TepWinUIWindowState state, TepWinUIWindow? main)
    {
        var old = _state;
        _state = state;
        // Only what changes: a host can have its own settings for the rest.
        if (AppWindow.Presenter is OverlappedPresenter presenter)
        {
            if (old.CanMinimize != state.CanMinimize) presenter.IsMinimizable = state.CanMinimize;
            if (old.CanResize != state.CanResize) SetResizable(presenter, state.CanResize);
        }
        if (old.CanClose != state.CanClose)
        {
            _ = EnableMenuItem(GetSystemMenu(Handle, false), SC_CLOSE, state.CanClose ? 0u : MF_GRAYED);
        }
        if (old.StaysAboveMainWindow != state.StaysAboveMainWindow) StayAbove(state.StaysAboveMainWindow && main != this ? main : null);
        if (old.MovesByBackground != state.MovesByBackground)
        {
            if (state.MovesByBackground) RootHost.PointerPressed += MoveByBackground;
            else RootHost.PointerPressed -= MoveByBackground;
        }
        if (old.FitsContent != state.FitsContent)
        {
            if (state.FitsContent) { Store.BatchApplied += QueueFit; RootHost.Loaded += OnLoadedToFit; QueueFit(); }
            else
            {
                Store.BatchApplied -= QueueFit;
                RootHost.Loaded -= OnLoadedToFit;
                if (AppWindow.Presenter is OverlappedPresenter resizable) SetResizable(resizable, state.CanResize);
            }
        }
    }

    private static void SetResizable(OverlappedPresenter presenter, bool canResize)
    {
        if (presenter.IsResizable == canResize && presenter.IsMaximizable == canResize) return;
        presenter.IsResizable = canResize;
        presenter.IsMaximizable = canResize;
    }

    // MARK: In front of the main window

    /// <summary>Windows keeps a window in front of its owner, and minimizes it with that.</summary>
    private void StayAbove(TepWinUIWindow? owner)
    {
        _owner?._owned.Remove(this);
        _owner = owner;
        owner?._owned.Add(this);
        SetWindowLongPtrW(Handle, GWLP_HWNDPARENT, owner?.Handle ?? 0);
    }

    /// <summary>Before the window goes: Windows would end those it owns with it, and the app with them.</summary>
    internal void LetGoOfOwned()
    {
        foreach (var window in _owned.ToList()) window.StayAbove(null);
        _owner?._owned.Remove(this);
        _owner = null;
    }

    // MARK: Moving and resizing

    private void MoveByBackground(object sender, PointerRoutedEventArgs e)
    {
        // Controls keep a press for themselves, so this one is on nothing.
        if (e.Handled || !e.GetCurrentPoint(RootHost).Properties.IsLeftButtonPressed) return;
        e.Handled = true;
        MoveWithMouse();
    }

    /// <summary>How far the last move by a view got, for tests.</summary>
    internal string MoveReport { get; private set; } = "never asked to move";

    private bool _isFollowingMouse;

    /// <summary>
    /// The window follows the mouse until its button is up; Escape puts it back. Windows' own move (SC_MOVE)
    /// can't do it: WinUI often keeps the mouse that was pressed in it, and the window then stays, or sticks to the mouse.
    /// </summary>
    internal void MoveWithMouse()
    {
        if (_isFollowingMouse) return;
        if (!IsMouseDown()) { MoveReport = "asked, but no button was down"; return; }
        if (AppWindow.Presenter is not OverlappedPresenter presenter) { MoveReport = "asked, but it has no frame"; return; }
        GetCursorPos(out var start);
        var from = AppWindow.Position;
        var wasMaximized = presenter.State == OverlappedPresenterState.Maximized;
        if (wasMaximized)
        {
            // It gets its own size back, with the mouse as far along its top as before.
            var along = (start.X - from.X) / (double)Math.Max(1, AppWindow.Size.Width);
            var top = from.Y;
            presenter.Restore();
            from = new((int)(start.X - along * AppWindow.Size.Width), top);
            AppWindow.Move(from);
        }
        var steps = 0;
        _isFollowingMouse = true;
        MoveReport = "following the mouse";
        void Stop(string why)
        {
            CompositionTarget.Rendering -= Follow;
            Closed -= OnClosed;
            _isFollowingMouse = false;
            MoveReport = $"moved {steps} times, until {why}";
        }
        void OnClosed(object sender, WindowEventArgs e) => Stop("it closed");
        void Follow(object? sender, object e)
        {
            if (!IsMouseDown()) { Stop("the button was up"); return; }
            if (GetAsyncKeyState(0x1B) < 0)
            {
                AppWindow.Move(from);
                if (wasMaximized) presenter.Maximize();
                Stop("Escape");
                return;
            }
            GetCursorPos(out var now);
            var to = new Windows.Graphics.PointInt32(from.X + now.X - start.X, from.Y + now.Y - start.Y);
            if (to == AppWindow.Position) return;
            AppWindow.Move(to);
            steps++;
        }
        CompositionTarget.Rendering += Follow;
        Closed += OnClosed;
    }

    /// <summary>The first button, or the second for someone who has them swapped.</summary>
    private static bool IsMouseDown() => GetAsyncKeyState(0x01) < 0 || GetAsyncKeyState(0x02) < 0;

    [DllImport("user32.dll")]
    private static extern bool GetCursorPos(out Windows.Graphics.PointInt32 at);

    [DllImport("user32.dll")]
    private static extern short GetAsyncKeyState(int key);

    // Rooted for as long as the window calls it.
    private SubclassProc? _resizeProc;

    /// <summary>Tells the app when the person starts and stops resizing the window, and when Windows' settings change.</summary>
    private void WatchResizing()
    {
        var isResizing = false;
        _resizeProc = (hwnd, message, wParam, lParam, _, _) =>
        {
            var says = message switch { WM_SIZING => true, WM_EXITSIZEMOVE => false, _ => isResizing };
            if (says != isResizing)
            {
                isResizing = says;
                _nativeBridge?.SetResizing(says);
            }
            // After this message, which can come while the app is being asked something.
            if (message == WM_SETTINGCHANGE) DispatcherQueue.TryEnqueue(TepWinUIApplication.SyncAccessibility);
            return DefSubclassProc(hwnd, message, wParam, lParam);
        };
        var handle = Handle;
        SetWindowSubclass(handle, _resizeProc, 1, 0);
        Closed += (_, _) => RemoveWindowSubclass(handle, _resizeProc, 1);
    }

    // MARK: Its size

    private bool _isFitQueued;

    private void OnLoadedToFit(object sender, RoutedEventArgs e) => QueueFit();

    private void QueueFit()
    {
        if (_isFitQueued) return;
        _isFitQueued = true;
        DispatcherQueue.TryEnqueue(DispatcherQueuePriority.Low, () =>
        {
            _isFitQueued = false;
            if (_state.FitsContent) FitContent();
        });
    }

    /// <summary>Gives the window the size of its content if that doesn't stretch. People can't resize it then.</summary>
    private void FitContent()
    {
        if (!RootHost.IsLoaded || AppWindow.Presenter is not OverlappedPresenter presenter) return;
        if (Renderer.CurrentRootElement is not FrameworkElement root) return;
        var stretches = root.HorizontalAlignment == HorizontalAlignment.Stretch || root.VerticalAlignment == VerticalAlignment.Stretch;
        SetResizable(presenter, _state.CanResize && stretches);
        if (stretches) return;
        var size = Measure(null, null);
        if (size.Width < 1 || size.Height < 1) return;
        if (Math.Abs(size.Width - RootHost.ActualWidth) >= 1 || Math.Abs(size.Height - RootHost.ActualHeight) >= 1) ResizeClient(size.Width, size.Height);
        if (_hasFitted) return;
        _hasFitted = true;
        Place(takesSize: false); // its place at an edge depends on the size, which it has only now
    }

    private bool _hasFitted;

    /// <summary>The size that the content takes of one that is offered; null means any.</summary>
    private (double Width, double Height) Measure(double? width, double? height)
    {
        if (Renderer.CurrentRootElement is not { } root) return (0, 0);
        root.Measure(new Size(width ?? double.PositiveInfinity, height ?? double.PositiveInfinity));
        var size = root.DesiredSize;
        root.InvalidateMeasure();
        return (Math.Ceiling(size.Width), Math.Ceiling(size.Height));
    }

    /// <summary>
    /// Gives the window the size and place that its scene asks for (.defaultWindowPlacement, .defaultPosition), if it
    /// does. Call it before the window is first shown, after giving it a size. An app's other windows do so themselves.
    /// </summary>
    public void TakeScenePlacement() => Place(takesSize: true);

    private void Place(bool takesSize)
    {
        if (_nativeBridge is null) return;
        var scale = GetDpiForWindow(Handle) / 96.0;
        if (scale <= 0) scale = 1;
        var area = DisplayArea.GetFromWindowId(AppWindow.Id, DisplayAreaFallback.Nearest);
        var (outer, size, display, work) = (AppWindow.Size, AppWindow.ClientSize, area.OuterBounds, area.WorkArea);
        var placed = _nativeBridge.Place(
            (size.Width / scale, size.Height / scale - TitleBarHeight), (display.Width / scale, display.Height / scale),
            ((work.X - display.X) / scale, (work.Y - display.Y) / scale, work.Width / scale, work.Height / scale),
            ((outer.Width - size.Width) / scale, (outer.Height - size.Height) / scale + TitleBarHeight), Measure);
        if (takesSize && placed is { Width: > 0, Height: > 0 }) ResizeClient(Math.Min(placed.Width.Value, 10_000), Math.Min(placed.Height.Value, 10_000));
        if (placed is { X: null, Y: null }) return;
        int Pixels(double? points, int start, int now) => points is { } p ? start + (int)Math.Round(Math.Clamp(p, -100_000, 100_000) * scale) : now;
        var (x, y, _, _) = WindowPlacement.Fit(
            (Pixels(placed.X, display.X, AppWindow.Position.X), Pixels(placed.Y, display.Y, AppWindow.Position.Y), AppWindow.Size.Width, AppWindow.Size.Height),
            (work.X, work.Y, work.Width, work.Height));
        AppWindow.Move(new Windows.Graphics.PointInt32(x, y));
    }

    private const uint WM_SETTINGCHANGE = 0x001A, WM_SIZING = 0x0214, WM_EXITSIZEMOVE = 0x0232;
    private const uint SC_CLOSE = 0xF060, MF_GRAYED = 1;
    private const int GWLP_HWNDPARENT = -8;

    private delegate nint SubclassProc(nint hwnd, uint message, nint wParam, nint lParam, nuint id, nuint data);

    [DllImport("comctl32.dll")]
    private static extern bool SetWindowSubclass(nint hwnd, SubclassProc proc, nuint id, nuint data);

    [DllImport("comctl32.dll")]
    private static extern bool RemoveWindowSubclass(nint hwnd, SubclassProc proc, nuint id);

    [DllImport("comctl32.dll")]
    private static extern nint DefSubclassProc(nint hwnd, uint message, nint wParam, nint lParam);

    [DllImport("user32.dll")]
    private static extern nint SetWindowLongPtrW(nint hwnd, int index, nint value);

    [DllImport("user32.dll")]
    private static extern nint GetSystemMenu(nint hwnd, bool revert);

    [DllImport("user32.dll")]
    private static extern int EnableMenuItem(nint menu, uint item, uint flags);
}
