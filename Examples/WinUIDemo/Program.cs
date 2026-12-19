using System.Runtime.InteropServices;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using StrataWinUI.Host;

namespace StrataWinUIDemo;

/// <summary>
/// Live WinUI 3 host running Swift's multi-screen <c>StrataShowcaseView</c> compiled into
/// <c>StrataApp.dll</c>: the Windows counterpart of Examples/AndroidDemo's MainActivity, with no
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

public sealed class DemoApp : StrataWinUIApplication
{
    [DllImport("StrataApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong strata_demo_create_winui_showcase_session();

    private StrataWinUIWindow? _window;

    protected override void OnStrataLaunched(LaunchActivatedEventArgs args)
    {
        _window = OpenSessionWindow("StrataUI Showcase", strata_demo_create_winui_showcase_session());
        _window.AppWindow.Resize(new Windows.Graphics.SizeInt32(1000, 760));
        _window.Activate();
    }
}
