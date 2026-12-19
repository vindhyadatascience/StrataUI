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

    public StrataWinUIWindow(string title, StrataWinUIStore store, IStrataWinUIEventSink eventSink)
    {
        Title = title;
        SystemBackdrop = new MicaBackdrop();

        Store = store;
        Renderer = new StrataWinUIRenderer(store, eventSink);
        Renderer.RootElementChanged += OnRootElementChanged;

        if (eventSink is StrataWinUINativeBridge nativeBridge)
        {
            nativeBridge.RegisterWakeupCallback(() =>
            {
                DispatcherQueue.TryEnqueue(() => nativeBridge.DrainPending());
            });
        }

        if (Renderer.CurrentRootElement is { } initialRoot)
        {
            Content = initialRoot;
        }
    }

    private void OnRootElementChanged(UIElement? element)
    {
        if (DispatcherQueue.HasThreadAccess)
        {
            Content = element;
        }
        else
        {
            DispatcherQueue.TryEnqueue(() => Content = element);
        }
    }
}
