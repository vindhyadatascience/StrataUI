using System.Runtime.InteropServices;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using StrataWinUI.Host;

namespace StrataWinUI.Launcher;

/// <summary>
/// Manifest placed next to <c>StrataWinUI.Launcher.exe</c> by <c>strata package --target windows</c>.
/// </summary>
public sealed class StrataAppManifest
{
    [JsonPropertyName("appName")]
    public string AppName { get; set; } = "StrataUI App";

    [JsonPropertyName("dllName")]
    public string DllName { get; set; } = "StrataApp.dll";

    [JsonPropertyName("entrySymbol")]
    public string EntrySymbol { get; set; } = "strata_winui_create_registered_app_session";

    [JsonPropertyName("windowTitle")]
    public string? WindowTitle { get; set; }

    [JsonPropertyName("width")]
    public int Width { get; set; } = 1000;

    [JsonPropertyName("height")]
    public int Height { get; set; } = 760;

    public static StrataAppManifest Load(string baseDirectory, string[] args)
    {
        var manifest = new StrataAppManifest();
        var path = Path.Combine(baseDirectory, "strata-app.json");
        if (File.Exists(path))
        {
            var json = File.ReadAllText(path);
            var parsed = JsonSerializer.Deserialize<StrataAppManifest>(json);
            if (parsed is not null)
            {
                manifest = parsed;
            }
        }

        for (var i = 0; i < args.Length - 1; i++)
        {
            switch (args[i])
            {
                case "--dll":
                    manifest.DllName = args[++i];
                    break;
                case "--entry":
                    manifest.EntrySymbol = args[++i];
                    break;
                case "--title":
                    manifest.WindowTitle = args[++i];
                    break;
            }
        }

        return manifest;
    }
}

public static class Program
{
    [STAThread]
    private static void Main(string[] args)
    {
        var manifest = StrataAppManifest.Load(AppContext.BaseDirectory, args);
        WinRT.ComWrappersSupport.InitializeComWrappers();
        Application.Start(_launchParams =>
        {
            SynchronizationContext.SetSynchronizationContext(
                new DispatcherQueueSynchronizationContext(DispatcherQueue.GetForCurrentThread()));
            _ = new GenericStrataApp(manifest);
        });
    }
}

public sealed class GenericStrataApp : StrataWinUIApplication
{
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
    private delegate ulong CreateSessionDelegate();

    private readonly StrataAppManifest _manifest;
    private StrataWinUIWindow? _window;

    public GenericStrataApp(StrataAppManifest manifest)
    {
        _manifest = manifest;
    }

    protected override void OnStrataLaunched(LaunchActivatedEventArgs args)
    {
        var sessionId = CreateSwiftSession();
        var title = string.IsNullOrWhiteSpace(_manifest.WindowTitle)
            ? _manifest.AppName
            : _manifest.WindowTitle;
        _window = OpenSessionWindow(title, sessionId);
        var width = Math.Clamp(_manifest.Width, 320, 3840);
        var height = Math.Clamp(_manifest.Height, 240, 2160);
        _window.AppWindow.Resize(new Windows.Graphics.SizeInt32(width, height));
        _window.Activate();
    }

    private ulong CreateSwiftSession()
    {
        var dllPath = Path.IsPathRooted(_manifest.DllName)
            ? _manifest.DllName
            : Path.Combine(AppContext.BaseDirectory, _manifest.DllName);
        var lib = NativeLibrary.Load(File.Exists(dllPath) ? dllPath : _manifest.DllName);

        string[] candidates =
        [
            _manifest.EntrySymbol,
            "strata_winui_create_registered_app_session",
            "strata_demo_create_winui_showcase_session",
            "strata_demo_create_winui_session",
        ];

        foreach (var symbol in candidates)
        {
            if (string.IsNullOrWhiteSpace(symbol)) continue;
            if (NativeLibrary.TryGetExport(lib, symbol, out var fnPtr))
            {
                var create = Marshal.GetDelegateForFunctionPointer<CreateSessionDelegate>(fnPtr);
                var sessionId = create();
                if (sessionId != 0)
                {
                    return sessionId;
                }
            }
        }

        throw new EntryPointNotFoundException(
            $"Could not find a non-zero StrataUI WinUI session export (tried '{_manifest.EntrySymbol}') in '{_manifest.DllName}'.");
    }
}
