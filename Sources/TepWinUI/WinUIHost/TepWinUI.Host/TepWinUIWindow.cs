using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;

namespace TepWinUI.Host;

/// <summary>
/// Native Windows 11 WinUI 3 Window hosting a Swift-driven [TepWinUIStore] and [TepWinUIRenderer]
/// with Fluent Mica backdrop and automatic DispatcherQueue thread marshaling.
/// </summary>
public sealed class TepWinUIWindow : Window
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
    private readonly TextBlock _titleText = new() { VerticalAlignment = VerticalAlignment.Center };

    public TepWinUIWindow(string title, TepWinUIStore store, ITepWinUIEventSink eventSink)
    {
        Title = title;
        SystemBackdrop = new MicaBackdrop();
        _titleText.Text = title;
        _titleText.Style = (Style)Application.Current.Resources["CaptionTextBlockStyle"];
        _titleBar.Children.Add(_titleText);
        ExtendsContentIntoTitleBar = true;
        SetTitleBar(_titleBar);

        Store = store;
        Renderer = new TepWinUIRenderer(store, eventSink);
        Renderer.RootElementChanged += OnRootElementChanged;
        Renderer.AttachThemeProbeHost(_themeProbes);

        if (eventSink is TepWinUINativeBridge nativeBridge)
        {
            _nativeBridge = nativeBridge;
            nativeBridge.RegisterWakeupCallback(() =>
            {
                DispatcherQueue.TryEnqueue(() => nativeBridge.DrainPending());
            });
        }

        // RootHost lives as long as the window, so one subscription follows the system theme
        // across root swaps and reports it to Swift (@Environment(\.colorScheme)).
        RootHost.ActualThemeChanged += (sender, _) => SyncTheme(sender.ActualTheme);
        RootHost.Loaded += (_, _) => SyncTheme(RootHost.ActualTheme);
        // The host re-resolves theme brushes it has applied (dividers, secondary text, fills).
        RootHost.ActualThemeChanged += (sender, _) => Renderer.ApplyTheme(sender.ActualTheme);
        RootHost.Loaded += (_, _) => Renderer.ApplyTheme(RootHost.ActualTheme);
        // Report live window dimensions into Swift (@Environment(\.viewportSize) & size classes).
        RootHost.SizeChanged += (_, e) => _nativeBridge?.SetViewportSize(e.NewSize.Width, e.NewSize.Height);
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
    /// effective pixels (SwiftUI points) below the title bar, whatever the display scale. <c>AppWindow.Resize</c>
    /// takes physical pixels, so at 150% a 1280 x 820 request would give an 853 x 547 window.
    /// </summary>
    public void ResizeClient(double width, double height)
    {
        var scale = GetDpiForWindow(WinRT.Interop.WindowNative.GetWindowHandle(this)) / 96.0;
        if (scale <= 0) scale = 1;
        AppWindow.ResizeClient(new Windows.Graphics.SizeInt32(
            (int)Math.Round(width * scale), (int)Math.Round((height + TitleBarHeight) * scale)));
    }

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    private static extern uint GetDpiForWindow(nint hwnd);
}
