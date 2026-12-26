using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;

namespace TepWinUI.Host;

/// <summary>
/// Native Windows 11 WinUI 3 Window hosting a Swift-driven [TepWinUIStore] and [TepWinUIRenderer]
/// with Fluent Mica backdrop and automatic DispatcherQueue thread marshaling.
/// </summary>
public sealed partial class TepWinUIWindow : Window
{
    public TepWinUIStore Store { get; }
    public TepWinUIRenderer Renderer { get; }

    /// <summary>
    /// Fixed window content that hosts the Swift root view. Keeping it stable means the root
    /// view's alignment and <c>.padding</c> (its Margin) lay out against the window, as a SwiftUI
    /// window centers its content, and swapping the Swift root doesn't replace Window.Content.
    /// </summary>
    // Transparent (not null) background: Mica still shows through, and the host is hit-testable
    // and renders at full window size (e.g. for RenderTargetBitmap captures).
    public Grid RootHost { get; } = new() { Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent) };

    /// <summary>Hidden elements that resolve theme brushes for the window's theme (strata-637.18).</summary>
    private readonly Grid _themeProbes = new() { Visibility = Visibility.Collapsed };

    private readonly TepWinUINativeBridge? _nativeBridge;

    /// <summary>
    /// The window's own title bar (content extends into it, as Windows 11 apps do): Mica runs to
    /// the top edge behind the title, and the system draws its caption buttons over the row's end.
    /// </summary>
    public const double TitleBarHeight = 40;
    private readonly Grid _titleBar = new() { Height = TitleBarHeight, Padding = new Thickness(16, 0, 0, 0) };
    private readonly StackPanel _titleRow = new() { Orientation = Orientation.Horizontal, Spacing = 12, VerticalAlignment = VerticalAlignment.Center };
    private readonly TextBlock _titleText = new() { VerticalAlignment = VerticalAlignment.Center };

    public TepWinUIWindow(string title, TepWinUIStore store, ITepWinUIEventSink eventSink)
    {
        TepLostFocus.Watch();
        _sceneTitle = Title = title;
        SystemBackdrop = new MicaBackdrop();
        CoverUntilDrawn();
        _titleText.Text = title;
        _titleText.Style = (Style)Application.Current.Resources["CaptionTextBlockStyle"];
        _titleRow.Children.Add(TitleIcon);
        _titleRow.Children.Add(_titleText);
        _titleBar.Children.Add(_titleRow);
        ShowProgramIcon();
        ExtendsContentIntoTitleBar = true;
        SetTitleBar(_titleBar);

        Store = store;
        Renderer = new TepWinUIRenderer(store, eventSink) { IsWindowCovered = true };
        Renderer.RootElementChanged += OnRootElementChanged;
        Renderer.WindowToolbarHiddenChanged += SetTitleBarHidden;
        Renderer.PageTitleChanged += page =>
        {
            _pageTitle = page;
            NameWindow();
        };
        Renderer.WindowTabsChanged += ShowTabs;
        Renderer.AttachThemeProbeHost(_themeProbes);
        Closed += (_, _) =>
        {
            CloseTabs();
            Renderer.CloseNativeViews();
        };

        if (eventSink is TepWinUINativeBridge nativeBridge)
        {
            _nativeBridge = nativeBridge;
            nativeBridge.RegisterWakeupCallback(() =>
            {
                DispatcherQueue.TryEnqueue(() => nativeBridge.DrainPending());
            });
            FollowFrames(nativeBridge);
        }

        // RootHost lives as long as the window, so one subscription follows the system theme
        // across root swaps and reports it to Swift (@Environment(\.colorScheme)).
        RootHost.ActualThemeChanged += (sender, _) => SyncTheme(sender.ActualTheme);
        RootHost.Loaded += (_, _) => SyncTheme(RootHost.ActualTheme);
        // The host re-resolves theme brushes it has applied (dividers, secondary text, fills).
        RootHost.ActualThemeChanged += (sender, _) => Renderer.ApplyTheme(sender.ActualTheme);
        RootHost.Loaded += (_, _) => Renderer.ApplyTheme(RootHost.ActualTheme);
        // Report live window dimensions into Swift (@Environment(\.viewportSize) & size classes).
        RootHost.SizeChanged += (_, e) => Renderer.QueueWindowSize(
            DispatcherQueue, e.NewSize, size => _nativeBridge?.SetViewportSize(size.Width, size.Height));
        RootHost.Loaded += (_, _) =>
        {
            if (RootHost.ActualWidth > 0 && RootHost.ActualHeight > 0)
            {
                _nativeBridge?.SetViewportSize(RootHost.ActualWidth, RootHost.ActualHeight);
            }
        };

        var frame = new Grid();
        frame.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        frame.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
        Grid.SetRow(RootHost, 1);
        frame.Children.Add(_titleBar);
        frame.Children.Add(RootHost);
        Content = frame;
        AttachRootElement(Renderer.CurrentRootElement);
        WatchResizing();
    }

    /// <summary>
    /// Keeps the window off the screen until its content has been drawn. Windows shows a new
    /// window at once, so it would open blank (white, or black in the dark theme) for the tenth
    /// of a second or so that the first frame takes.
    /// </summary>
    private void CoverUntilDrawn()
    {
        SetCloaked(true);
        var frames = 0;
        var timer = DispatcherQueue.CreateTimer();
        void Uncover()
        {
            timer.Stop();
            CompositionTarget.Rendering -= OnRendering;
            SetCloaked(false);
            Renderer.IsWindowCovered = false;
        }
        // Rendering (not Rendered) is raised for every frame while it has a handler, also when
        // nothing changes. The first draws the content and the second has it on the window's surface; waiting longer can wait for a later, slow layout.
        void OnRendering(object? sender, object e)
        {
            // A view that waits for its size is not in the frames so far.
            if (Renderer.HasUnsizedViews)
            {
                frames = 0;
                return;
            }
            if (!RootHost.IsLoaded || ++frames < FramesBeforeShown) return;
            _ = DwmFlush();
            Uncover();
        }
        // Never leave a window hidden, should no frame be reported.
        timer.Interval = TimeSpan.FromSeconds(2);
        timer.IsRepeating = false;
        timer.Tick += (_, _) =>
        {
            WasShownUndrawn = true;
            Uncover();
        };
        void OnActivated(object sender, WindowActivatedEventArgs e)
        {
            Activated -= OnActivated;
            CompositionTarget.Rendering += OnRendering;
            timer.Start();
        }
        Activated += OnActivated;
        Closed += (_, _) =>
        {
            timer.Stop();
            CompositionTarget.Rendering -= OnRendering;
        };
    }

    internal void ReportScenePhase(TepScenePhase phase) => _nativeBridge?.SetScenePhase(phase);
    internal void ReportActive(bool isActive) => _nativeBridge?.SetWindowActive(isActive);

    private string _sceneTitle;
    private string? _pageTitle;
    private bool _isNamedByApp;

    /// <summary>Gives the window a title of its own, such as the name of its document.</summary>
    internal void ShowTitle(string title)
    {
        (_sceneTitle, _isNamedByApp) = (title, true);
        _titleText.Text = title;
        NameWindow();
    }

    /// <summary>
    /// The taskbar and Alt+Tab tell the windows of a scene apart by their pages. The title bar doesn't repeat the page's
    /// title, which heads the page.
    /// </summary>
    private void NameWindow()
    {
        var name = _isNamedByApp || string.IsNullOrEmpty(_pageTitle) || _pageTitle == _sceneTitle ? _sceneTitle : $"{_pageTitle} - {_sceneTitle}";
        if (Title != name) Title = name;
    }

    private const int FramesBeforeShown = 3;

    /// <summary>Whether the window was shown because its content took too long, for tests.</summary>
    internal bool WasShownUndrawn { get; private set; }

    private void SetCloaked(bool cloaked)
    {
        var value = cloaked ? 1 : 0;
        const int DWMWA_CLOAK = 13;
        _ = DwmSetWindowAttribute(WinRT.Interop.WindowNative.GetWindowHandle(this), DWMWA_CLOAK, ref value, sizeof(int));
    }

    /// <summary>
    /// <c>.toolbar(.hidden, for: .windowToolbar)</c>: no title and no caption buttons. The row
    /// keeps its height and still drags the window; it fades back in when it returns.
    /// </summary>
    private void SetTitleBarHidden(bool hidden)
    {
        _titleBar.OpacityTransition = hidden ? null : new ScalarTransition { Duration = TimeSpan.FromMilliseconds(350) };
        _titleBar.Opacity = hidden ? 0 : 1;
        _titleBar.IsHitTestVisible = !hidden; // no tabs to click unseen
        AppWindow.TitleBar.PreferredHeightOption = hidden
            ? Microsoft.UI.Windowing.TitleBarHeightOption.Collapsed : Microsoft.UI.Windowing.TitleBarHeightOption.Standard;
    }

    private void OnRootElementChanged(UIElement? element)
    {
        if (DispatcherQueue.HasThreadAccess)
        {
            AttachRootElement(element);
        }
        else
        {
            DispatcherQueue.TryEnqueue(() => AttachRootElement(element));
        }
    }

    private void AttachRootElement(UIElement? element)
    {
        RootHost.Children.Clear();
        if (element is not null)
        {
            RootHost.Children.Add(element);
        }
        RootHost.Children.Add(_themeProbes); // after the content: RootHost.Children[0] stays the root view
    }

    private void SyncTheme(ElementTheme theme)
    {
        _nativeBridge?.SetColorScheme(theme == ElementTheme.Dark);
        // The caption buttons follow the system theme, not the content they are drawn over.
        AppWindow.TitleBar.PreferredTheme = theme == ElementTheme.Dark
            ? Microsoft.UI.Windowing.TitleBarTheme.Dark : Microsoft.UI.Windowing.TitleBarTheme.Light;
    }

    /// <summary>
    /// Sizes the window so its client area is <paramref name="width"/> x <paramref name="height"/>
    /// effective pixels (SwiftUI points) below the title bar, whatever the display scale. <c>AppWindow</c>
    /// takes physical pixels, so at 150% a 1280 x 820 request would give an 853 x 547 window.
    /// The window stays inside its display's work area, smaller than asked if it has to be.
    /// </summary>
    public void ResizeClient(double width, double height)
    {
        var scale = GetDpiForWindow(WinRT.Interop.WindowNative.GetWindowHandle(this)) / 96.0;
        if (scale <= 0) scale = 1;
        // Not AppWindow.ResizeClient: it adds the height of the system's title bar, which this window has no room for.
        var (outer, client) = (AppWindow.Size, AppWindow.ClientSize);
        AppWindow.Resize(new Windows.Graphics.SizeInt32(
            (int)Math.Round(width * scale) + outer.Width - client.Width,
            (int)Math.Round((height + TitleBarHeight) * scale) + outer.Height - client.Height));
        // Windows places a new window before it has this size, which can put its end off the display.
        var work = Microsoft.UI.Windowing.DisplayArea.GetFromWindowId(AppWindow.Id, Microsoft.UI.Windowing.DisplayAreaFallback.Nearest).WorkArea;
        var frame = (AppWindow.Position.X, AppWindow.Position.Y, AppWindow.Size.Width, AppWindow.Size.Height);
        var fitted = WindowPlacement.Fit(frame, (work.X, work.Y, work.Width, work.Height));
        if (fitted != frame) AppWindow.MoveAndResize(new Windows.Graphics.RectInt32(fitted.X, fitted.Y, fitted.Width, fitted.Height));
    }

    /// <summary>
    /// Moves a new window off the place of one that is already open, which it would hide. Call it after giving the window a
    /// size, before <see cref="TakeScenePlacement"/>.
    /// </summary>
    internal void StepAside(IEnumerable<TepWinUIWindow> others)
    {
        var work = Microsoft.UI.Windowing.DisplayArea.GetFromWindowId(AppWindow.Id, Microsoft.UI.Windowing.DisplayAreaFallback.Nearest).WorkArea;
        var (x, y) = WindowPlacement.StepAside(
            (AppWindow.Position.X, AppWindow.Position.Y, AppWindow.Size.Width, AppWindow.Size.Height),
            others.Where(w => w != this && w.AppWindow.IsVisible).Select(w => (w.AppWindow.Position.X, w.AppWindow.Position.Y)).ToList(),
            (int)Math.Round(TitleBarHeight * Math.Max(1, GetDpiForWindow(WinRT.Interop.WindowNative.GetWindowHandle(this)) / 96.0)),
            (work.X, work.Y, work.Width, work.Height));
        if ((x, y) != (AppWindow.Position.X, AppWindow.Position.Y)) AppWindow.Move(new Windows.Graphics.PointInt32(x, y));
    }

    /// <summary>
    /// The smallest size the person can give the window, in effective pixels (SwiftUI points) with
    /// the title bar, on whichever display it is.
    /// </summary>
    public void SetMinimumSize(double width, double height)
    {
        MinimumSize = (width, height);
        void Apply()
        {
            if (AppWindow.Presenter is not Microsoft.UI.Windowing.OverlappedPresenter presenter) return;
            var scale = GetDpiForWindow(WinRT.Interop.WindowNative.GetWindowHandle(this)) / 96.0;
            if (scale <= 0) scale = 1;
            presenter.PreferredMinimumWidth = (int)Math.Round(width * scale);
            presenter.PreferredMinimumHeight = (int)Math.Round(height * scale);
        }
        Apply();
        if (_applyMinimumSize is null) RootHost.Loaded += (_, _) => RootHost.XamlRoot.Changed += (_, _) => _applyMinimumSize?.Invoke();
        _applyMinimumSize = Apply; // again when the window moves to a display with another scale
    }

    private Action? _applyMinimumSize;

    internal (double Width, double Height)? MinimumSize { get; private set; }

    [System.Runtime.InteropServices.DllImport("dwmapi.dll")]
    private static extern int DwmFlush();

    [System.Runtime.InteropServices.DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(nint hwnd, int attribute, ref int value, int size);

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    private static extern uint GetDpiForWindow(nint hwnd);
}
