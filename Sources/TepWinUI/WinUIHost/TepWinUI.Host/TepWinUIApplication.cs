using System.Runtime.ExceptionServices;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Markup;
using Microsoft.UI.Xaml.XamlTypeInfo;
using TepWinUI.Core;
using Windows.ApplicationModel.DataTransfer;
using Windows.Graphics;
using Windows.System;

namespace TepWinUI.Host;

/// <summary>
/// Base class for a code-only WinUI 3 app (no App.xaml) that hosts Swift TepUI sessions.
/// It supplies what the XAML compiler would otherwise generate and what every Tep host needs:
/// <list type="bullet">
/// <item>WinUI's control metadata (<see cref="IXamlMetadataProvider"/>); without it the framework
/// cannot resolve control types and startup fails.</item>
/// <item>The Fluent control styles (<see cref="XamlControlsResources"/>), which Tep's renderer
/// looks up (for example AccentButtonStyle).</item>
/// <item>The documented load order: the Swift native library is loaded on the UI thread before any
/// session is created (see <see cref="TepWinUINativeBridge.Preload"/>).</item>
/// </list>
/// Start it from <c>Main</c> with <see cref="Run"/>, or <see cref="RunSingleInstance"/> for one copy that receives links (or <see cref="Application.Start"/>), and build the app with
/// <c>DISABLE_XAML_GENERATED_MAIN</c>, an app.manifest declaring Windows 10/11 and PerMonitorV2,
/// and Windows App SDK 1.8 or later. Examples/WinUIDemo is a complete example.
/// </summary>
public abstract partial class TepWinUIApplication : Application, IXamlMetadataProvider
{
    private static readonly Dictionary<string, TepWinUIWindow> AuxiliaryWindows = new();
    private static readonly Dictionary<ulong, TepWinUIWindow> SessionWindows = new();

    // Created on first lookup, as XAML-generated apps do: a field initializer would run before the
    // Application base constructor and create a WinUI object before the Application exists.
    private XamlControlsXamlMetaDataProvider? _xamlMetadata;
    private XamlControlsXamlMetaDataProvider XamlMetadata => _xamlMetadata ??= new();

    /// <summary>
    /// Native Swift library name or full path to preload on the UI thread (defaults to <c>"TepApp"</c>).
    /// Override this in custom hosts or launchers that load an app-specific DLL filename.
    /// </summary>
    protected virtual string NativeLibraryName => "TepApp";

    /// <summary>
    /// The UI thread's stack size under <see cref="Run"/>: 8 MB, what a macOS app's main thread
    /// has. A Windows process's main thread gets the executable's default of 1 MB, which a deep
    /// SwiftUI view tree can exhaust while it renders (Swift frames are large, much larger in
    /// unoptimized builds), ending the process with a stack overflow.
    /// </summary>
    public const int DefaultUIThreadStackSize = 8 * 1024 * 1024;

    /// <summary>
    /// Runs the app: starts WinUI on a new STA thread with a SwiftUI-sized stack, creates the
    /// application there with <paramref name="createApp"/>, and returns when it exits. Call it from
    /// <c>Main</c> before anything loads the Swift library, so the UI thread is the one that loads
    /// it (the Swift runtime takes that thread as its main thread; see
    /// <see cref="TepWinUINativeBridge.Preload"/>).
    /// </summary>
    public static void Run(Func<Application> createApp, int stackSize = DefaultUIThreadStackSize)
    {
        ExceptionDispatchInfo? failure = null;
        var uiThread = new Thread(() =>
        {
            try
            {
                WinRT.ComWrappersSupport.InitializeComWrappers();
                Application.Start(launch =>
                {
                    SynchronizationContext.SetSynchronizationContext(
                        new Microsoft.UI.Dispatching.DispatcherQueueSynchronizationContext(Microsoft.UI.Dispatching.DispatcherQueue.GetForCurrentThread()));
                    createApp();
                });
            }
            catch (Exception error)
            {
                failure = ExceptionDispatchInfo.Capture(error);
            }
        }, stackSize)
        {
            Name = "UI",
        };
        uiThread.SetApartmentState(ApartmentState.STA);
        uiThread.Start();
        uiThread.Join();
        failure?.Throw();
    }

    public IXamlType GetXamlType(Type type) => XamlMetadata.GetXamlType(type);
    public IXamlType GetXamlType(string fullName) => XamlMetadata.GetXamlType(fullName);
    public XmlnsDefinition[] GetXmlnsDefinitions() => XamlMetadata.GetXmlnsDefinitions();

    protected sealed override void OnLaunched(LaunchActivatedEventArgs args)
    {
        Resources.MergedDictionaries.Add(new XamlControlsResources());
        TepWinUINativeBridge.Preload(NativeLibraryName);
        ApplyAppAccent(Resources);
        TepWinUINativeBridge.EnableMultiWindow();
        ConnectLinks();
        SyncAccessibility();
        TepCanvasText.AnswerSwift();
        OnTepLaunched(args);
    }

    /// <summary>
    /// Makes the app's accent (its AccentColor color set, as on Apple platforms) the accent of
    /// every Fluent control and of SwiftUI's accentColor. The theme brushes read these shades:
    /// light-theme fills Dark1 and text Dark2/Dark3; dark-theme fills Light2 and text Light3.
    /// </summary>
    internal static void ApplyAppAccent(ResourceDictionary resources)
    {
        if (TepWinUINativeBridge.AppAccentColors() is not { } accent ||
            !TryParseArgb(accent.Light, out var light) || !TryParseArgb(accent.Dark, out var dark))
        {
            return; // keep the Windows accent
        }
        ApplyAccent(resources, light, dark);
    }

    internal static void ApplyAccent(ResourceDictionary resources, Windows.UI.Color light, Windows.UI.Color dark)
    {
        resources["SystemAccentColor"] = light;
        resources["SystemAccentColorDark1"] = light;
        resources["SystemAccentColorDark2"] = Mix(light, Microsoft.UI.Colors.Black, 0.15);
        resources["SystemAccentColorDark3"] = Mix(light, Microsoft.UI.Colors.Black, 0.30);
        resources["SystemAccentColorLight1"] = Mix(dark, Microsoft.UI.Colors.Black, 0.10);
        resources["SystemAccentColorLight2"] = dark;
        resources["SystemAccentColorLight3"] = Mix(dark, Microsoft.UI.Colors.White, 0.25);
        ApplyTextOnAccent(resources, "Light", light);
        ApplyTextOnAccent(resources, "Default", dark); // WinUI's name for the dark theme
    }

    /// <summary>
    /// The labels of prominent buttons, check marks and the knobs of switches: white, as on Apple platforms,
    /// unless the accent is too pale for it. Windows has them black in the dark theme, where it
    /// expects a pale accent. The controls' own brushes are these same objects.
    /// </summary>
    private static void ApplyTextOnAccent(ResourceDictionary resources, string theme, Windows.UI.Color accent)
    {
        var text = ContrastWithWhite(accent) >= 3 ? Microsoft.UI.Colors.White : Microsoft.UI.Colors.Black;
        void Paint(ResourceDictionary dictionary)
        {
            foreach (var merged in dictionary.MergedDictionaries) Paint(merged);
            if (!dictionary.ThemeDictionaries.TryGetValue(theme, out var found) || found is not ResourceDictionary brushes) return;
            foreach (var (key, alpha) in new[] { ("TextOnAccentFillColorPrimaryBrush", (byte)0xFF), ("TextOnAccentFillColorSecondaryBrush", (byte)0xB3) })
            {
                if (brushes.TryGetValue(key, out var value) && value is Microsoft.UI.Xaml.Media.SolidColorBrush brush)
                    brush.Color = Windows.UI.Color.FromArgb(alpha, text.R, text.G, text.B);
            }
        }
        Paint(resources);
    }

    /// <summary>From 1 (white itself) to 21 (black), as WCAG has it.</summary>
    private static double ContrastWithWhite(Windows.UI.Color color)
    {
        static double Linear(byte channel) => channel / 255.0 is var c && c <= 0.04045 ? c / 12.92 : Math.Pow((c + 0.055) / 1.055, 2.4);
        return 1.05 / (0.2126 * Linear(color.R) + 0.7152 * Linear(color.G) + 0.0722 * Linear(color.B) + 0.05);
    }

    private static Windows.UI.Color Mix(Windows.UI.Color color, Windows.UI.Color toward, double amount)
    {
        byte Channel(byte from, byte to) => (byte)Math.Round(from + (to - from) * amount);
        return Windows.UI.Color.FromArgb(color.A, Channel(color.R, toward.R), Channel(color.G, toward.G), Channel(color.B, toward.B));
    }

    private static bool TryParseArgb(string hex, out Windows.UI.Color color)
    {
        color = default;
        var digits = hex.TrimStart('#');
        if (digits.Length != 8 || !uint.TryParse(digits, System.Globalization.NumberStyles.HexNumber, null, out var argb)) return false;
        color = Windows.UI.Color.FromArgb((byte)(argb >> 24), (byte)(argb >> 16), (byte)(argb >> 8), (byte)argb);
        return true;
    }

    /// <summary>Called once WinUI resources are loaded and the Swift native library is preloaded.</summary>
    protected abstract void OnTepLaunched(LaunchActivatedEventArgs args);

    /// <summary>
    /// Opens a window on a Swift session created by one of the Swift DLL's exported
    /// <c>tepui_*_create_winui_session</c> functions. The window owns the session: closing it
    /// disposes the bridge, which destroys the Swift session. Also wires Swift multi-window
    /// (<c>Window</c>/<c>Settings</c>), <c>openURL</c>, clipboard and file dialog host commands automatically.
    /// Call <see cref="Window.Activate"/> on the result to show it.
    /// </summary>
    /// <param name="beforeInitialSync">Runs after the window exists and before the first tree
    /// sync, e.g. to subscribe to <see cref="TepWinUIRenderer.UnsupportedNodeRendered"/>.</param>
    /// <exception cref="InvalidOperationException">The session id is 0 (creation failed).</exception>
    public static TepWinUIWindow OpenSessionWindow(
        string title, ulong sessionId, Action<TepWinUIWindow>? beforeInitialSync = null)
    {
        if (sessionId == 0)
        {
            throw new InvalidOperationException(
                "Swift session creation returned 0. Create sessions on the UI thread after Preload(); " +
                "the Swift library writes the reason to stderr.");
        }

        var store = new TepWinUIStore();
        var bridge = new TepWinUINativeBridge(sessionId, store);
        TepWinUINativeBridge.EnableMultiWindow(); // for an app that isn't a TepWinUIApplication
        bridge.HostCommandReceived += HandleHostCommand;
        var window = new TepWinUIWindow(title, store, bridge);
        _mainWindow ??= window;
        SessionWindows[sessionId] = window;
        // Raised for the person's ways to close a window, not for Window.Close().
        window.AppWindow.Closing += (_, args) => args.Cancel = !window.LetsPersonClose || !bridge.CanClose();
        window.Closed += (_, _) =>
        {
            window.LetGoOfOwned();
            bridge.Dispose();
            SessionWindows.Remove(sessionId);
            if (_mainWindow == window) _mainWindow = null;
            FrontOrder.Remove(window);
            QueuePhase();
        };
        beforeInitialSync?.Invoke(window);
        bridge.SyncInitialTree(); // after the window: the renderer subscribes to store events
        FollowPhase(window.DispatcherQueue);
        return window;
    }

    internal static IReadOnlyCollection<TepWinUIWindow> OpenWindows => SessionWindows.Values;

    private static void HandleHostCommand(TepWinUIHostCommand cmd)
    {
        switch (cmd.Action)
        {
            case "open" when !string.IsNullOrEmpty(cmd.Id) && cmd.SessionId is ulong sid && sid != 0:
            {
                if (AuxiliaryWindows.TryGetValue(cmd.Id, out var existing))
                {
                    ShowInFront(existing);
                    return;
                }
                var auxTitle = string.IsNullOrWhiteSpace(cmd.Title) ? cmd.Id : cmd.Title;
                var auxWindow = OpenSessionWindow(auxTitle, sid);
                if (cmd.Width is double w && cmd.Height is double h && w > 0 && h > 0)
                {
                    // The scene's size is in points: scale it for the display.
                    auxWindow.ResizeClient(Math.Clamp(w, 280, 3840), Math.Clamp(h, 200, 2160));
                }
                if (cmd.IsLikeMain && _mainWindow?.MinimumSize is var (width, height)) auxWindow.SetMinimumSize(width, height);
                auxWindow.StepAside(SessionWindows.Values);
                auxWindow.TakeScenePlacement();
                AuxiliaryWindows[cmd.Id] = auxWindow;
                auxWindow.Closed += (_, _) => AuxiliaryWindows.Remove(cmd.Id);
                ShowInFront(auxWindow);
                break;
            }
            case "dismiss" when !string.IsNullOrEmpty(cmd.Id):
            {
                if (AuxiliaryWindows.Remove(cmd.Id, out var existing))
                {
                    existing.Close();
                }
                break;
            }
            case "title" when cmd.Title is not null && SessionWindows.TryGetValue(cmd.SessionId ?? 0, out var titled):
                titled.ShowTitle(cmd.Title);
                break;
            case "activate" when SessionWindows.TryGetValue(cmd.SessionId ?? 0, out var presented):
                ShowInFront(presented);
                break;
            case "close" when SessionWindows.TryGetValue(cmd.SessionId ?? 0, out var closing):
                // Not while the answer is still being handled by the session that goes with it.
                closing.DispatcherQueue.TryEnqueue(closing.Close);
                break;
            case "move" when SessionWindows.TryGetValue(cmd.SessionId ?? 0, out var moved):
                moved.MoveWithMouse();
                break;
            case "hide" when SessionWindows.TryGetValue(cmd.SessionId ?? 0, out var hidden):
                hidden.AppWindow.Hide();
                break;
            case "show" when SessionWindows.TryGetValue(cmd.SessionId ?? 0, out var shown):
                shown.AppWindow.Show();
                ShowInFront(shown);
                break;
            case "window" when cmd.Window is not null && SessionWindows.TryGetValue(cmd.SessionId ?? 0, out var changed):
                changed.Apply(cmd.Window, _mainWindow);
                break;
            case "openURL" when !string.IsNullOrWhiteSpace(cmd.Url):
            {
                if (Uri.TryCreate(cmd.Url, UriKind.Absolute, out var uri))
                {
                    _ = Launcher.LaunchUriAsync(uri);
                }
                break;
            }
            case "copyClipboard" when cmd.ClipboardText is "":
                Clipboard.Clear();
                break;
            case "copyClipboard" when cmd.ClipboardText is not null:
            {
                var pkg = new DataPackage();
                pkg.SetText(cmd.ClipboardText);
                // A local text also goes when the app quits.
                if (cmd.ClipboardIsLocal) Clipboard.SetContentWithOptions(pkg, new ClipboardContentOptions { IsAllowedInHistory = false, IsRoamable = false });
                else Clipboard.SetContent(pkg);
                break;
            }
            case "chooseFiles" when cmd.Files is not null:
            {
                var owner = SessionWindows.GetValueOrDefault(cmd.SessionId ?? 0) ?? WindowInFront();
                TepFileDialogs.Show(
                    owner is null ? 0 : WinRT.Interop.WindowNative.GetWindowHandle(owner), cmd.Files, TepWinUINativeBridge.AnswerFiles);
                break;
            }
        }
    }
}
