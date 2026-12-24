using System.Runtime.InteropServices;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using TepWinUI.Host;

namespace TepWinUI.Launcher;

/// <summary>
/// Manifest placed next to <c>TepWinUI.Launcher.exe</c> by <c>tepui package --target windows</c>.
/// </summary>
public sealed class TepAppManifest
{
    [JsonPropertyName("appName")]
    public string AppName { get; set; } = "TepUI App";

    [JsonPropertyName("dllName")]
    public string DllName { get; set; } = "TepApp.dll";

    [JsonPropertyName("entrySymbol")]
    public string EntrySymbol { get; set; } = "tepui_winui_create_registered_app_session";

    [JsonPropertyName("windowTitle")]
    public string? WindowTitle { get; set; }

    /// <summary>Link schemes the app opens. With any, the app also runs only once.</summary>
    [JsonPropertyName("linkSchemes")]
    public string[] LinkSchemes { get; set; } = [];

    [JsonPropertyName("width")]
    public int Width { get; set; } = 1000;

    [JsonPropertyName("height")]
    public int Height { get; set; } = 760;

    public static TepAppManifest Load(string baseDirectory, string[] args)
    {
        var manifest = new TepAppManifest();
        var path = Path.Combine(baseDirectory, "tepui-app.json");
        if (File.Exists(path))
        {
            var json = File.ReadAllText(path);
            var parsed = JsonSerializer.Deserialize<TepAppManifest>(json);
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
        var manifest = TepAppManifest.Load(AppContext.BaseDirectory, args);
        if (manifest.LinkSchemes.Length > 0)
        {
            TepWinUIApplication.RunSingleInstance(manifest.AppName, manifest.LinkSchemes, () => new GenericTepApp(manifest));
        }
        else
        {
            TepWinUIApplication.Run(() => new GenericTepApp(manifest));
        }
    }
}

public sealed class GenericTepApp : TepWinUIApplication
{
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
    private delegate ulong CreateSessionDelegate();

    private readonly TepAppManifest _manifest;
    private TepWinUIWindow? _window;

    public GenericTepApp(TepAppManifest manifest)
    {
        _manifest = manifest;
    }

    protected override string NativeLibraryName
    {
        get
        {
            var dllPath = Path.IsPathRooted(_manifest.DllName)
                ? _manifest.DllName
                : Path.Combine(AppContext.BaseDirectory, _manifest.DllName);
            return File.Exists(dllPath) ? dllPath : _manifest.DllName;
        }
    }

    protected override void OnTepLaunched(LaunchActivatedEventArgs args)
    {
        var sessionId = CreateSwiftSession();
        var title = string.IsNullOrWhiteSpace(_manifest.WindowTitle)
            ? _manifest.AppName
            : _manifest.WindowTitle;
        _window = OpenSessionWindow(title, sessionId);
        var width = Math.Clamp(_manifest.Width, 320, 3840);
        var height = Math.Clamp(_manifest.Height, 240, 2160);
        _window.AppWindow.Resize(new Windows.Graphics.SizeInt32(width, height));
        _window.TakeScenePlacement();
        _window.Activate();
    }

    private ulong CreateSwiftSession()
    {
        var lib = TepWinUI.Core.TepWinUINativeBridge.Preload(NativeLibraryName);

        string[] candidates =
        [
            _manifest.EntrySymbol,
            "tepui_winui_create_registered_app_session",
            "tepui_demo_create_winui_showcase_session",
            "tepui_demo_create_winui_session",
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
            $"Could not find a non-zero TepUI WinUI session export (tried '{_manifest.EntrySymbol}') in '{_manifest.DllName}'.");
    }
}
