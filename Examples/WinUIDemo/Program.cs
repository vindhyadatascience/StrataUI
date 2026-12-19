using System.Runtime.InteropServices;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using TepWinUI.Host;

namespace TepWinUIDemo;

/// <summary>
/// Live WinUI 3 host running Swift's multi-screen <c>TepShowcaseView</c> compiled into
/// <c>TepApp.dll</c>: the Windows counterpart of Examples/AndroidDemo's MainActivity, with no
/// app-specific interop code beyond naming the session's export.
/// </summary>
public static class Program
{
    [STAThread]
    private static void Main()
    {
        WinRT.ComWrappersSupport.InitializeComWrappers();
        Application.Start(_launchParams =>
        {
            SynchronizationContext.SetSynchronizationContext(
                new DispatcherQueueSynchronizationContext(DispatcherQueue.GetForCurrentThread()));
            _ = new DemoApp();
        });
    }
}

public sealed class DemoApp : TepWinUIApplication
{
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_showcase_session();

    private TepWinUIWindow? _window;

    protected override void OnTepLaunched(LaunchActivatedEventArgs args)
    {
        _window = OpenSessionWindow("TepUI Showcase", tepui_demo_create_winui_showcase_session());
        _window.AppWindow.Resize(new Windows.Graphics.SizeInt32(1000, 760));
        _window.Activate();
    }
}
