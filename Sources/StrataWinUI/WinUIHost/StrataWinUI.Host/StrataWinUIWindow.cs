using Microsoft.UI.Xaml;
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

    private readonly StrataWinUINativeBridge? _nativeBridge;
    private FrameworkElement? _observedRoot;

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

        if (Renderer.CurrentRootElement is { } initialRoot)
        {
            AttachRootElement(initialRoot);
        }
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
        if (_observedRoot is not null)
        {
            _observedRoot.ActualThemeChanged -= OnActualThemeChanged;
            _observedRoot = null;
        }

        Content = element;

        if (element is FrameworkElement fe)
        {
            _observedRoot = fe;
            fe.ActualThemeChanged += OnActualThemeChanged;
            SyncTheme(fe.ActualTheme);
        }
    }

    private void OnActualThemeChanged(FrameworkElement sender, object args)
    {
        SyncTheme(sender.ActualTheme);
    }

    private void SyncTheme(ElementTheme theme)
    {
        _nativeBridge?.SetColorScheme(theme == ElementTheme.Dark);
    }
}
