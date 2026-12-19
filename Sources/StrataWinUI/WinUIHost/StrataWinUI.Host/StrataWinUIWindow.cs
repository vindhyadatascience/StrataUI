using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using StrataWinUI.Core;

namespace StrataWinUI.Host;

/// <summary>
/// Native Windows 11 WinUI 3 Window hosting a Swift-driven [StrataWinUIStore] and [StrataWinUIRenderer]
/// with Fluent Mica backdrop and automatic DispatcherQueue thread marshaling.
/// </summary>
public sealed class StrataWinUIWindow : Window
{
    public StrataWinUIStore Store { get; }
    public StrataWinUIRenderer Renderer { get; }

    /// <summary>
    /// Fixed window content that hosts the Swift root view. Keeping it stable means the root
    /// view's alignment and <c>.padding</c> (its Margin) lay out against the window, as a SwiftUI
    /// window centers its content, and swapping the Swift root doesn't replace Window.Content.
    /// </summary>
    // Transparent (not null) background: Mica still shows through, and the host is hit-testable
    // and renders at full window size (e.g. for RenderTargetBitmap captures).
    public Grid RootHost { get; } = new() { Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent) };

    private readonly StrataWinUINativeBridge? _nativeBridge;

    public StrataWinUIWindow(string title, StrataWinUIStore store, IStrataWinUIEventSink eventSink)
    {
        Title = title;
        SystemBackdrop = new MicaBackdrop();

        Store = store;
        Renderer = new StrataWinUIRenderer(store, eventSink);
        Renderer.RootElementChanged += OnRootElementChanged;

        if (eventSink is StrataWinUINativeBridge nativeBridge)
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

        Content = RootHost;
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
    }

    private void SyncTheme(ElementTheme theme)
    {
        _nativeBridge?.SetColorScheme(theme == ElementTheme.Dark);
    }
}
