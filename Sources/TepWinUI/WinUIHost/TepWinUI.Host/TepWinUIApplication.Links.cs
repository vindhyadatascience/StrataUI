using System.Runtime.InteropServices;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Windowing;
using Microsoft.UI.Xaml;
using Microsoft.Windows.AppLifecycle;
using TepWinUI.Core;
using Windows.ApplicationModel.Activation;

namespace TepWinUI.Host;

/// <summary>
/// One running copy, and links (<c>scheme://…</c>) from other programs delivered to SwiftUI's
/// <c>.onOpenURL</c>.
/// </summary>
public abstract partial class TepWinUIApplication
{
    private static IncomingLinks? _links;
    private static DispatcherQueue? _uiQueue;
    private static TepWinUIWindow? _mainWindow;

    [DllImport("user32.dll")]
    private static extern bool AllowSetForegroundWindow(uint processId);

    [DllImport("user32.dll")]
    private static extern bool SetForegroundWindow(nint window);

    /// <summary>
    /// Runs the app as <see cref="Run"/> does, but once: starting it again brings the window that
    /// was in front last forward instead, as macOS does. A link with one of <paramref name="linkSchemes"/>
    /// reaches <c>.onOpenURL</c>, whether it started the app or found it running.
    /// <para>Windows has to know that the app opens the scheme. A packaged app declares
    /// <c>windows.protocol</c> in its manifest; an installer writes
    /// <c>Software\Classes\&lt;scheme&gt;</c>, with the command <c>"app.exe" "%1"</c>.</para>
    /// </summary>
    /// <param name="instanceKey">Names the app among running programs; the same in every version.</param>
    public static void RunSingleInstance(
        string instanceKey, IEnumerable<string> linkSchemes, Func<Application> createApp, int stackSize = DefaultUIThreadStackSize)
    {
        WinRT.ComWrappersSupport.InitializeComWrappers();
        var links = _links = new IncomingLinks(linkSchemes);
        var instance = AppInstance.FindOrRegisterForKey(instanceKey);
        var activation = AppInstance.GetCurrent().GetActivatedEventArgs();
        if (!instance.IsCurrent)
        {
            // Only the program the person just started may bring another one's window forward.
            AllowSetForegroundWindow(instance.ProcessId);
            // Off this thread: it is single-threaded, and waiting on it would block the hand-over.
            if (!Task.Run(() => instance.RedirectActivationToAsync(activation).AsTask()).Wait(TimeSpan.FromSeconds(10)))
            {
                Console.Error.WriteLine("The running app did not answer.");
            }
            return;
        }
        instance.Activated += (_, args) =>
        {
            ReceiveLink(links, args);
            _uiQueue?.TryEnqueue(BringForward);
        };
        ReceiveLink(links, activation);
        Run(createApp, stackSize);
    }

    private static void ReceiveLink(IncomingLinks links, AppActivationArguments? activation)
    {
        switch (activation?.Data)
        {
            case IProtocolActivatedEventArgs protocol:
                links.Receive(protocol.Uri?.OriginalString);
                break;
            case ILaunchActivatedEventArgs launch:
                links.ReceiveCommandLine(launch.Arguments);
                break;
        }
    }

    /// <summary>Swift is loaded: it takes links from here on, and keeps one until a view can.</summary>
    private static void ConnectLinks()
    {
        var queue = _uiQueue = DispatcherQueue.GetForCurrentThread();
        _links?.Connect(link => queue.TryEnqueue(() => TepWinUINativeBridge.DeliverOpenUrl(link)));
    }

    private static void BringForward()
    {
        if (WindowInFront() is not { } window) return;
        if (window.AppWindow.Presenter is OverlappedPresenter { State: OverlappedPresenterState.Minimized } presenter) presenter.Restore();
        window.Activate();
        SetForegroundWindow(WinRT.Interop.WindowNative.GetWindowHandle(window));
    }
}
