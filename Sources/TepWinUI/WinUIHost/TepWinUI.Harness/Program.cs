using System.Runtime.InteropServices;
using System.Runtime.InteropServices.WindowsRuntime;
using System.Text;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Automation.Provider;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Controls.Primitives;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Markup;
using Microsoft.UI.Xaml.Media.Imaging;
using Microsoft.UI.Xaml.XamlTypeInfo;
using TepWinUI.Core;
using TepWinUI.Host;
using Windows.Graphics.Imaging;
using Windows.Storage.Streams;

namespace TepWinUI.Harness;

/// <summary>
/// Usage: TepWinUI.Harness.exe [--scenario demo] [--out DIR] [--theme light|dark] [--interactive]
///   --scenario     which Swift session to mount (see <see cref="Scenarios"/>)
///   --out          directory for &lt;scenario&gt;.png and &lt;scenario&gt;.tree.txt (default: ./harness-out)
///   --interactive  keep the window open after the checks instead of exiting
/// Exit code 0 when every check passes, 1 when any fails, 2 on a harness error.
/// </summary>
public static class Program
{
    [DllImport("kernel32.dll")]
    private static extern uint SetErrorMode(uint mode);

    [STAThread]
    private static int Main(string[] args)
    {
        // Fail fast instead of blocking on a crash dialog if the native side traps.
        SetErrorMode(0x0001 | 0x0002);

        var options = HarnessOptions.Parse(args);
        Directory.CreateDirectory(options.OutDir);
        HarnessApp.LogPath = Path.Combine(options.OutDir, $"{options.Scenario}.log");
        File.WriteAllText(HarnessApp.LogPath, "");
        HarnessApp.Log($"harness start (pid {Environment.ProcessId}, {RuntimeInformation.ProcessArchitecture})");
        var exitCode = 2;
        WinRT.ComWrappersSupport.InitializeComWrappers();
        Log0("Application.Start");
        Application.Start(_ignored =>
        {
            var context = new DispatcherQueueSynchronizationContext(DispatcherQueue.GetForCurrentThread());
            SynchronizationContext.SetSynchronizationContext(context);
            Log0("constructing HarnessApp");
            _ = new HarnessApp(options, code => exitCode = code);
        });
        return exitCode;
    }

    private static void Log0(string message) => HarnessApp.Log(message);
}

public sealed record HarnessOptions(string Scenario, string OutDir, bool Interactive, ApplicationTheme? Theme)
{
    public static HarnessOptions Parse(string[] args)
    {
        string scenario = "demo", outDir = Path.Combine(Environment.CurrentDirectory, "harness-out");
        var interactive = false;
        ApplicationTheme? theme = null;
        for (var i = 0; i < args.Length; i++)
        {
            switch (args[i])
            {
                case "--scenario": scenario = args[++i]; break;
                case "--out": outDir = Path.GetFullPath(args[++i]); break;
                // The display's own unless given. A light one sends the app no update of its own at
                // the start, so what the first tree gets wrong stays wrong.
                case "--theme": theme = args[++i] == "dark" ? ApplicationTheme.Dark : ApplicationTheme.Light; break;
                case "--interactive": interactive = true; break;
                default: throw new ArgumentException($"Unknown argument '{args[i]}'");
            }
        }
        return new HarnessOptions(scenario, outDir, interactive, theme);
    }
}

/// <summary>Harness app: opens one scenario's Swift session, checks it, and exits.</summary>
public sealed class HarnessApp : TepWinUIApplication
{
    private readonly HarnessOptions _options;
    private readonly Action<int> _setExitCode;
    private TepWinUIWindow? _window;
    private readonly List<string> _unsupported = new();

    public HarnessApp(HarnessOptions options, Action<int> setExitCode)
    {
        _options = options;
        _setExitCode = setExitCode;
        if (options.Theme is { } theme) RequestedTheme = theme;
        UnhandledException += (_, e) =>
        {
            Log($"UNHANDLED: {e.Exception}");
            _setExitCode(2);
            e.Handled = true;
            Exit();
        };
    }

    protected override void OnTepLaunched(LaunchActivatedEventArgs args)
    {
        Log("launched: Fluent resources merged, TepApp.dll preloaded on the UI thread");
        var scenario = Scenarios.Get(_options.Scenario);
        var sessionId = scenario.CreateSession();
        Log($"Swift session {sessionId} created");
        if (sessionId == 0)
        {
            Log("FAIL: Swift session creation returned 0 (see stderr for the TepUI diagnostic)");
            _setExitCode(1);
            Exit();
            return;
        }

        CustomerPage.Register();
        _window = OpenSessionWindow($"Tep harness: {scenario.Name}", sessionId, window =>
        {
            window.Renderer.NativeViewFactories["ConformanceHost"] = _ => new Border
            {
                Child = new TextBlock { Text = "WinUI Native Host" },
            };
            window.Renderer.UnsupportedNodeRendered += node =>
                _unsupported.Add($"Swift sent '{node.Kind}' (handle {node.Handle}{(node.NativeViewType is { } t ? $", {t}" : "")}) with no WinUI mapping");
        });
        _window.Closed += (_, _) => _isClosed = true;
        Log($"initial tree synced: {_window.Store.Nodes.Count} nodes");
        // The same size in points on every display, and so the same size class and layouts.
        var scale = GetDpiForWindow(WinRT.Interop.WindowNative.GetWindowHandle(_window)) / 96.0;
        _window.AppWindow.Resize(new Windows.Graphics.SizeInt32((int)(900 * scale), (int)(700 * scale)));
        _window.Activate();
        Log("window activated");
        // scenes.first-frame: a window isn't on the screen before its content is drawn.
        _coveredAtFirst = IsCloaked(_window);
        _sinceActivated.Start();

        if (_window.RootHost.Children.FirstOrDefault() is FrameworkElement root)
        {
            root.Loaded += async (_, _) => await RunChecksAsync(scenario, root);
        }
        else
        {
            Log("FAIL: window has no content after SyncInitialTree()");
            _setExitCode(1);
            Exit();
        }
    }

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    private static extern uint GetDpiForWindow(nint hwnd);

    private bool _coveredAtFirst;
    private bool _isClosed;
    private readonly System.Diagnostics.Stopwatch _sinceActivated = new();

    internal static bool IsCloaked(Window window)
    {
        const int DWMWA_CLOAKED = 14;
        _ = DwmGetWindowAttribute(WinRT.Interop.WindowNative.GetWindowHandle(window), DWMWA_CLOAKED, out var cloaked, sizeof(int));
        return cloaked != 0;
    }

    [System.Runtime.InteropServices.DllImport("dwmapi.dll")]
    private static extern int DwmGetWindowAttribute(nint hwnd, int attribute, out int value, int size);

    private async Task RunChecksAsync(Scenario scenario, FrameworkElement root)
    {
        var failures = new List<string>();
        try
        {
            // Let layout and the first composition frame settle before capturing.
            await Task.Delay(500);
            Directory.CreateDirectory(_options.OutDir);

            var ctx = new HarnessContext(root, failures, stage => CaptureAsync(root, stage), _window?.Renderer, _window);
            foreach (var u in _unsupported) failures.Add(u);
            if (_options.Scenario == "windowtoolbar")
            {
                // scenes.minimum-size: the window can't be made smaller than its minimum.
                var (window, scale) = (_window!.AppWindow, root.XamlRoot.RasterizationScale);
                var size = window.Size;
                _window.SetMinimumSize(400, 300);
                window.Resize(new Windows.Graphics.SizeInt32(200, 150));
                await Task.Delay(100);
                ctx.Expect(window.Size.Width >= 400 * scale - 1 && window.Size.Height >= 300 * scale - 1,
                    $"scenes.minimum-size: the window should stay at least {400 * scale:F0}x{300 * scale:F0} ({window.Size.Width}x{window.Size.Height})");
                window.Resize(size);
                await Task.Delay(200);
            }
            ctx.Expect(_coveredAtFirst, "scenes.first-frame: the window should stay off the screen until its content is drawn");
            // The host shows it after 2 s whatever happens, which would hide a missed frame. A large view may take most of that.
            while (IsCloaked(_window!) && _sinceActivated.ElapsedMilliseconds < 5000) await Task.Delay(10);
            Log($"on screen within {_sinceActivated.ElapsedMilliseconds} ms of activation");
            ctx.Expect(!IsCloaked(_window!) && _window is not TepWinUIWindow { WasShownUndrawn: true }, "scenes.first-frame: the window should be on the screen once its content is drawn");
            await CaptureAsync(root, "initial");
            await scenario.Check(ctx);
            if (_isClosed) _window = null; // The scenario was about closing it.
            foreach (var row in (_window?.Renderer.RowsLeftBehind() ?? []).Take(5)) ctx.Expect(false, $"rows: an update did not reach {row}");
            if (_window is not null) await CaptureAsync(root, "after-interaction");
        }
        catch (Exception ex)
        {
            failures.Add($"harness exception: {ex}");
        }

        foreach (var failure in failures) Log($"FAIL: {failure}");
        Log(failures.Count == 0
            ? $"PASS: scenario '{scenario.Name}' rendered and behaved as expected"
            : $"{failures.Count} check(s) failed in scenario '{scenario.Name}'");
        _setExitCode(failures.Count == 0 ? 0 : 1);

        if (!_options.Interactive)
        {
            // Release the captures' bitmaps while the UI thread still runs: exiting with some
            // alive crashed in WinUI's teardown now and then (0xC0000005, behind a dialog).
            for (var i = 0; i < 2; i++)
            {
                GC.Collect();
                GC.WaitForPendingFinalizers();
                await Task.Delay(100);
            }
            _window?.Close(); // disposes the bridge and destroys the Swift session
            Exit();
        }
    }

    private async Task CaptureAsync(FrameworkElement root, string stage)
    {
        var stem = Path.Combine(_options.OutDir, $"{_options.Scenario}.{stage}");
        File.WriteAllText(stem + ".tree.txt", VisualTreeDump.Describe(root));

        // Render the window's host, not the Swift root: RenderTargetBitmap excludes an element's
        // own Margin (where SwiftUI .padding lands) and the root's alignment within the window.
        UIElement target = _window?.RootHost ?? (UIElement)root;
        // While a dialog or flyout is open, capture it instead: popups render outside RootHost.
        // A ContentDialog's popup also holds a full-window smoke layer; capture the dialog box.
        var popups = VisualTreeHelper.GetOpenPopupsForXamlRoot(root.XamlRoot).Where(p => p.Child is not null).ToList();
        var dialogBox = popups.SelectMany(p => VisualTreeDump.Walk(p.Child)).OfType<FrameworkElement>()
            .FirstOrDefault(e => e.Name == "BackgroundElement" && e.ActualWidth > 0);
        var flyout = popups.Select(p => p.Child).OfType<FlyoutPresenter>().FirstOrDefault();
        if (dialogBox is not null) target = dialogBox;
        else if (flyout is not null) target = flyout;
        var bitmap = new RenderTargetBitmap();
        await bitmap.RenderAsync(target);
        if (bitmap.PixelWidth == 0 && target != _window?.RootHost && _window?.RootHost is { } host)
        {
            await bitmap.RenderAsync(host); // some popups (flyouts) don't render on their own
        }
        // The window draws on a transparent Mica backdrop, so flatten onto the theme's window
        // background; otherwise light-on-transparent text is invisible in the PNG.
        var pixels = FlattenOnto((await bitmap.GetPixelsAsync()).ToArray(), root.ActualTheme);
        using var stream = new InMemoryRandomAccessStream();
        var encoder = await BitmapEncoder.CreateAsync(BitmapEncoder.PngEncoderId, stream);
        var dpi = (_window?.Content?.XamlRoot?.RasterizationScale ?? 1.0) * 96;
        encoder.SetPixelData(
            BitmapPixelFormat.Bgra8, BitmapAlphaMode.Premultiplied,
            (uint)bitmap.PixelWidth, (uint)bitmap.PixelHeight, dpi, dpi, pixels);
        await encoder.FlushAsync();
        stream.Seek(0);
        var bytes = new byte[stream.Size];
        using (var reader = new DataReader(stream))
        {
            await reader.LoadAsync((uint)stream.Size);
            reader.ReadBytes(bytes);
        }
        File.WriteAllBytes(stem + ".png", bytes);
        Log($"captured {stem}.png ({bitmap.PixelWidth}x{bitmap.PixelHeight}, {root.ActualTheme} theme) and .tree.txt");
    }

    /// <summary>Composites premultiplied BGRA pixels over the Fluent window background color.</summary>
    private static byte[] FlattenOnto(byte[] bgra, ElementTheme theme)
    {
        // Fluent "SolidBackgroundFillColorBase": #202020 (dark) / #F3F3F3 (light).
        var bg = theme == ElementTheme.Dark ? (byte)0x20 : (byte)0xF3;
        for (var i = 0; i < bgra.Length; i += 4)
        {
            var inverseAlpha = 255 - bgra[i + 3];
            for (var c = 0; c < 3; c++)
            {
                bgra[i + c] = (byte)Math.Min(255, bgra[i + c] + bg * inverseAlpha / 255);
            }
            bgra[i + 3] = 255;
        }
        return bgra;
    }

    /// <summary>Flushed on every line, so the last line survives a native crash.</summary>
    internal static string? LogPath;

    internal static void Log(string message)
    {
        Console.WriteLine(message);
        System.Diagnostics.Debug.WriteLine(message);
        if (LogPath is not null) File.AppendAllText(LogPath, message + Environment.NewLine);
    }
}

/// <summary>Helpers that scenario checks use to find, drive, and assert on live WinUI elements.</summary>
public sealed class HarnessContext(FrameworkElement root, List<string> failures, Func<string, Task>? capture = null, TepWinUI.Host.TepWinUIRenderer? renderer = null, Window? window = null)
{
    public FrameworkElement Root { get; } = root;
    public Window Window => window ?? throw new InvalidOperationException("this check needs a window");
    public TepWinUI.Host.TepWinUIRenderer? Renderer { get; } = renderer;

    public IEnumerable<DependencyObject> All() => VisualTreeDump.Walk(Root);

    /// <summary>Elements Tep created, excluding the internals of WinUI control templates.</summary>
    public IEnumerable<DependencyObject> TepElements() => VisualTreeDump.WalkOutsideTemplates(Root);

    public T? Find<T>(Func<T, bool> predicate) where T : DependencyObject =>
        All().OfType<T>().FirstOrDefault(predicate);

    /// <summary>Writes &lt;scenario&gt;.&lt;stage&gt;.png and .tree.txt at this point of a check.</summary>
    public Task CaptureAsync(string stage) => capture?.Invoke(stage) ?? Task.CompletedTask;

    /// <summary>All elements including open popups (flyouts and menus live outside the window tree).</summary>
    public IEnumerable<DependencyObject> AllIncludingPopups() =>
        All().Concat(VisualTreeHelper.GetOpenPopupsForXamlRoot(Root.XamlRoot)
            .Where(p => p.Child is not null)
            .SelectMany(p => VisualTreeDump.Walk(p.Child)));

    /// <summary>The open ContentDialog, if any (it lives in the popup layer, not the Tep tree).</summary>
    public ContentDialog? OpenDialog() =>
        AllIncludingPopups().OfType<ContentDialog>().FirstOrDefault();

    public bool PopupHasText(string text) =>
        VisualTreeHelper.GetOpenPopupsForXamlRoot(Root.XamlRoot)
            .Where(p => p.Child is not null)
            .SelectMany(p => VisualTreeDump.Walk(p.Child))
            .Any(d => VisualTreeDump.TextOf(d) == text || d is TextBlock { Text: var t } && t == text);

    /// <summary>Closes open popups the way light dismiss (a click outside) does.</summary>
    public async Task LightDismissAsync()
    {
        foreach (var p in VisualTreeHelper.GetOpenPopupsForXamlRoot(Root.XamlRoot)) p.IsOpen = false;
        await Task.Delay(400);
    }

    public bool HasText(string text) =>
        All().Any(e => VisualTreeDump.TextOf(e) is { } t && t.Contains(text, StringComparison.Ordinal));

    public TextBlock? TextBlockWith(string text) => Find<TextBlock>(t => t.Text == text);

    /// <summary>An element's bounds in the Tep root's coordinate space.</summary>
    public Windows.Foundation.Rect BoundsOf(FrameworkElement element) =>
        element.TransformToVisual(Root).TransformBounds(
            new Windows.Foundation.Rect(0, 0, element.ActualWidth, element.ActualHeight));

    public Windows.Foundation.Rect? BoundsOfText(string text) =>
        TextBlockWith(text) is { } tb ? BoundsOf(tb) : null;

    /// <summary>Walks up from an element to the Tep-created element directly inside its stack.</summary>
    public FrameworkElement? StackChildOf(FrameworkElement? element)
    {
        for (var e = element; e is not null; e = VisualTreeHelper.GetParent(e) as FrameworkElement)
        {
            if (VisualTreeHelper.GetParent(e) is Panel) return e;
        }
        return null;
    }

    /// <summary>
    /// Presses and releases a key as the keyboard would (SendInput), to the focused element. Sent
    /// only while this process's window is in the foreground, so keys never reach another app.
    /// </summary>
    public async Task PressKeyAsync(Windows.System.VirtualKey key, bool withControl = false, bool withShift = false)
    {
        var foreground = NativeInput.GetForegroundWindow();
        NativeInput.GetWindowThreadProcessId(foreground, out var pid);
        if (pid != (uint)Environment.ProcessId)
        {
            failures.Add($"key {key}: the harness window is not in the foreground, so the key was not sent");
            return;
        }
        var inputs = new[]
        {
            NativeInput.Key((ushort)key, up: false),
            NativeInput.Key((ushort)key, up: true),
        };
        const ushort shift = (ushort)Windows.System.VirtualKey.Shift;
        if (withShift) inputs = [NativeInput.Key(shift, up: false), .. inputs, NativeInput.Key(shift, up: true)];
        const ushort control = (ushort)Windows.System.VirtualKey.Control;
        if (withControl) inputs = [NativeInput.Key(control, up: false), .. inputs, NativeInput.Key(control, up: true)];
        NativeInput.SendInput((uint)inputs.Length, inputs, System.Runtime.InteropServices.Marshal.SizeOf<NativeInput.INPUT>());
        await Task.Delay(150);
    }

    /// <summary>The mouse, or null while another app is in front. Disposing puts the pointer back.</summary>
    public HarnessMouse? TakeMouse()
    {
        NativeInput.GetWindowThreadProcessId(NativeInput.GetForegroundWindow(), out var pid);
        return pid == (uint)Environment.ProcessId ? new HarnessMouse(Root, WinRT.Interop.WindowNative.GetWindowHandle(Window), failures) : null;
    }

    /// <summary>Invokes any element that exposes the UI Automation Invoke pattern.</summary>
    public async Task InvokeAsync(UIElement element, string description)
    {
        var peer = FrameworkElementAutomationPeer.CreatePeerForElement(element);
        if (peer?.GetPattern(PatternInterface.Invoke) is IInvokeProvider invoker)
        {
            invoker.Invoke();
        }
        else
        {
            failures.Add($"{description} exposes no UI Automation Invoke pattern");
        }
        await Task.Delay(150);
    }

    /// <summary>Sets a text input's value as typing would (UI Automation Value pattern when exposed).</summary>
    public async Task SetTextAsync(UIElement element, string value, string description)
    {
        var peer = FrameworkElementAutomationPeer.CreatePeerForElement(element);
        if (peer?.GetPattern(PatternInterface.Value) is IValueProvider valueProvider)
        {
            valueProvider.SetValue(value);
        }
        else if (element is TextBox textBox)
        {
            // An AutoSuggestBox's template TextBox has no Value peer; editing it directly still
            // reaches the box as user input (only setting AutoSuggestBox.Text is programmatic).
            textBox.Text = value;
        }
        else
        {
            failures.Add($"{description} exposes no UI Automation Value pattern");
        }
        await Task.Delay(150);
    }

    /// <summary>Opens a drop-down (Menu) through UI Automation ExpandCollapse.</summary>
    public async Task<bool> ExpandAsync(string label)
    {
        var button = Find<ButtonBase>(b => VisualTreeDump.TextOf(b) == label);
        var peer = button is null ? null : FrameworkElementAutomationPeer.CreatePeerForElement(button);
        if (peer?.GetPattern(PatternInterface.ExpandCollapse) is IExpandCollapseProvider expander)
        {
            expander.Expand();
            await Task.Delay(400);
            return true;
        }
        failures.Add($"'{label}' is not an expandable menu button");
        return false;
    }

    public async Task InvokePopupButtonAsync(string label)
    {
        FrameworkElement? button = AllIncludingPopups().OfType<ButtonBase>().FirstOrDefault(b => VisualTreeDump.TextOf(b) == label);
        button ??= AllIncludingPopups().OfType<MenuFlyoutItem>().FirstOrDefault(i => i.Text == label);
        if (button is null)
        {
            failures.Add($"menu item '{label}' not found in any open popup");
            return;
        }
        await InvokeAsync(button, $"menu item '{label}'");
        await Task.Delay(250);
    }

    public void Expect(bool condition, string message)
    {
        if (!condition) failures.Add(message);
    }

    /// <summary>For what follows an answer from outside the window.</summary>
    public async Task ExpectSoonAsync(string text, string message)
    {
        for (var i = 0; i < 50 && !HasText(text); i++) await Task.Delay(100);
        Expect(HasText(text), $"{message} (no '{text}')");
    }

    public void ExpectText(string text) => Expect(HasText(text), $"expected visible text '{text}'");

    /// <summary>Clicks a button the way an assistive technology would (UI Automation Invoke).</summary>
    public async Task InvokeButtonAsync(string label)
    {
        var button = Find<ButtonBase>(b => VisualTreeDump.TextOf(b) == label);
        if (button is null)
        {
            failures.Add($"button '{label}' not found");
            return;
        }
        var peer = FrameworkElementAutomationPeer.CreatePeerForElement(button);
        if (peer?.GetPattern(PatternInterface.Invoke) is IInvokeProvider invoker)
        {
            invoker.Invoke();
        }
        else
        {
            failures.Add($"button '{label}' exposes no UI Automation Invoke pattern");
        }
        await Task.Delay(150);
    }

    /// <summary>Selects a TabView / NavigationView item via UI Automation.</summary>
    public async Task SelectNavigationItemAsync(string label)
    {
        var item = Find<NavigationViewItem>(n => VisualTreeDump.TextOf(n) == label);
        if (item is null)
        {
            failures.Add($"navigation item '{label}' not found");
            return;
        }
        var peer = FrameworkElementAutomationPeer.CreatePeerForElement(item);
        if (peer?.GetPattern(PatternInterface.SelectionItem) is ISelectionItemProvider selector)
        {
            selector.Select();
        }
        else if (peer?.GetPattern(PatternInterface.Invoke) is IInvokeProvider invoker)
        {
            invoker.Invoke();
        }
        else
        {
            failures.Add($"navigation item '{label}' exposes no UI Automation SelectionItem or Invoke pattern");
        }
        await Task.Delay(200);
    }
}

public static class VisualTreeDump
{
    public static IEnumerable<DependencyObject> Walk(DependencyObject node)
    {
        yield return node;
        var count = VisualTreeHelper.GetChildrenCount(node);
        for (var i = 0; i < count; i++)
        {
            foreach (var d in Walk(VisualTreeHelper.GetChild(node, i))) yield return d;
        }
    }

    public static IEnumerable<DependencyObject> WalkOutsideTemplates(DependencyObject node)
    {
        yield return node;
        if (node is NavigationView nv)
        {
            if (nv.PaneCustomContent is DependencyObject pane)
                foreach (var d in WalkOutsideTemplates(pane)) yield return d;
            if (nv.Content is DependencyObject content)
                foreach (var d in WalkOutsideTemplates(content)) yield return d;
            yield break;
        }
        if (node is ScrollViewer sv && sv.Content is DependencyObject svContent)
        {
            foreach (var d in WalkOutsideTemplates(svContent)) yield return d;
            yield break;
        }
        if (node is Control) yield break; // a Control's visual children come from its template
        var count = VisualTreeHelper.GetChildrenCount(node);
        for (var i = 0; i < count; i++)
        {
            foreach (var d in WalkOutsideTemplates(VisualTreeHelper.GetChild(node, i))) yield return d;
        }
    }

    public static string? TextOf(DependencyObject element) => element switch
    {
        TextBlock t => t.Text,
        TextBox b => string.IsNullOrEmpty(b.Text) ? b.PlaceholderText : b.Text,
        ToggleSwitch s => s.Header as string ?? Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(s),
        ComboBox c => c.Header as string,
        ContentControl c when c.Content is string s => s,
        ContentControl c when c.Content is TextBlock tb => tb.Text,
        FrameworkElement f when Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(f) is { Length: > 0 } name => name,
        _ => null,
    };

    /// <summary>Logical outline of the Tep-created elements (skips control template internals).</summary>
    public static string Describe(FrameworkElement root)
    {
        var sb = new StringBuilder();
        Append(root, 0, sb);
        return sb.ToString();
    }

    private static void Append(DependencyObject node, int depth, StringBuilder sb)
    {
        var text = TextOf(node);
        var extra = node switch
        {
            RangeBase r => $" value={r.Value}",
            ToggleSwitch s => $" isOn={s.IsOn}",
            ComboBox c => $" selected={c.SelectedIndex} items={c.Items.Count}",
            _ => "",
        };
        var size = node is FrameworkElement fe ? $" [{fe.ActualWidth:0}x{fe.ActualHeight:0}]" : "";
        sb.Append(' ', depth * 2).Append(node.GetType().Name).Append(size).Append(extra);
        if (text is not null) sb.Append(" \"").Append(text).Append('"');
        sb.AppendLine();

        // Don't descend into the internals of leaf controls; their templates are WinUI's, not ours.
        if (node is Control and not ContentControl and not ItemsControl) return;
        if (node is ButtonBase or ToggleSwitch) return;
        var count = VisualTreeHelper.GetChildrenCount(node);
        for (var i = 0; i < count; i++) Append(VisualTreeHelper.GetChild(node, i), depth + 1, sb);
    }
}

/// <summary>
/// Moves the mouse and uses its right button and wheel (SendInput), at points of the Tep root.
/// Nothing is sent where another app's window is under the pointer.
/// </summary>
public sealed class HarnessMouse : IDisposable
{
    private readonly FrameworkElement _root;
    private readonly nint _window;
    private readonly List<string> _failures;
    private readonly NativeInput.POINT _before;
    private bool _isRightDown, _isLeftDown;

    internal HarnessMouse(FrameworkElement root, nint window, List<string> failures)
    {
        (_root, _window, _failures) = (root, window, failures);
        NativeInput.GetCursorPos(out _before);
    }

    public async Task MoveAsync(Windows.Foundation.Point to)
    {
        var inWindow = _root.TransformToVisual(null).TransformPoint(to);
        var scale = _root.XamlRoot.RasterizationScale;
        var point = new NativeInput.POINT { X = (int)Math.Round(inWindow.X * scale), Y = (int)Math.Round(inWindow.Y * scale) };
        NativeInput.ClientToScreen(_window, ref point);
        // As the mouse itself moves: while a button is down, SetCursorPos tells the window nothing.
        var (left, top) = (NativeInput.GetSystemMetrics(76), NativeInput.GetSystemMetrics(77));
        var (width, height) = (NativeInput.GetSystemMetrics(78), NativeInput.GetSystemMetrics(79));
        int Part(int at, int from, int length) => (int)Math.Ceiling((at - from) * 65536.0 / length);
        await SendAsync(0x0001 | 0x4000 | 0x8000, 0, Part(point.X, left, width), Part(point.Y, top, height)); // move, all displays, absolute
    }

    public Task RightAsync(bool down)
    {
        if (down && !IsOverOwnWindow()) return Task.CompletedTask;
        _isRightDown = down;
        return SendAsync(down ? 0x0008u : 0x0010u, 0);
    }

    public Task LeftAsync(bool down)
    {
        if (down && !IsOverOwnWindow()) return Task.CompletedTask;
        _isLeftDown = down;
        return SendAsync(down ? 0x0002u : 0x0004u, 0);
    }

    /// <summary>The color on the screen at a point of the window, with all shadows and effects.</summary>
    public async Task<Windows.UI.Color> ColorAtAsync(Windows.Foundation.Point at)
    {
        await Task.Delay(100);
        var inWindow = _root.TransformToVisual(null).TransformPoint(at);
        var scale = _root.XamlRoot.RasterizationScale;
        var point = new NativeInput.POINT { X = (int)Math.Round(inWindow.X * scale), Y = (int)Math.Round(inWindow.Y * scale) };
        NativeInput.ClientToScreen(_window, ref point);
        var screen = NativeInput.GetDC(0);
        var color = NativeInput.GetPixel(screen, point.X, point.Y);
        NativeInput.ReleaseDC(0, screen);
        return Windows.UI.Color.FromArgb(255, (byte)color, (byte)(color >> 8), (byte)(color >> 16));
    }

    /// <summary>Two quick clicks, whatever the app does meanwhile: this doesn't wait for its thread.</summary>
    public Task DoubleClickAsync()
    {
        if (!IsOverOwnWindow()) return Task.CompletedTask;
        return Task.Run(() =>
        {
            foreach (var flag in new uint[] { 0x0002, 0x0004, 0x0002, 0x0004 })
            {
                NativeInput.SendInput(1, [NativeInput.Mouse(flag, 0, 0, 0)], System.Runtime.InteropServices.Marshal.SizeOf<NativeInput.INPUT>());
                Thread.Sleep(50);
            }
        });
    }

    /// <param name="notches">Positive turns the wheel away from the user, which scrolls up.</param>
    public Task WheelAsync(int notches) => IsOverOwnWindow() ? SendAsync(0x0800, notches * 120) : Task.CompletedTask;

    public void Dispose()
    {
        if (_isRightDown) _ = RightAsync(down: false);
        if (_isLeftDown) _ = LeftAsync(down: false);
        NativeInput.SetCursorPos(_before.X, _before.Y);
    }

    private bool IsOverOwnWindow()
    {
        NativeInput.GetCursorPos(out var at);
        NativeInput.GetWindowThreadProcessId(NativeInput.WindowFromPoint(at), out var pid);
        if (pid == (uint)Environment.ProcessId) return true;
        _failures.Add("mouse: another app's window is under the pointer, so nothing was sent");
        return false;
    }

    private static async Task SendAsync(uint flags, int data, int x = 0, int y = 0)
    {
        var inputs = new[] { NativeInput.Mouse(flags, data, x, y) };
        NativeInput.SendInput(1, inputs, System.Runtime.InteropServices.Marshal.SizeOf<NativeInput.INPUT>());
        await Task.Delay(150);
    }
}

internal static class NativeInput
{
    [System.Runtime.InteropServices.StructLayout(System.Runtime.InteropServices.LayoutKind.Sequential)]
    public struct POINT
    {
        public int X;
        public int Y;
    }

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    public static extern bool GetCursorPos(out POINT point);

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    public static extern bool SetCursorPos(int x, int y);

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    public static extern nint GetDC(nint hWnd);

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    public static extern int ReleaseDC(nint hWnd, nint dc);

    [System.Runtime.InteropServices.DllImport("gdi32.dll")]
    public static extern uint GetPixel(nint dc, int x, int y);

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    public static extern int GetSystemMetrics(int index);

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    public static extern bool ClientToScreen(nint hWnd, ref POINT point);

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    public static extern nint WindowFromPoint(POINT point);

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    public static extern nint SendMessageW(nint window, uint message, nint wParam, nint lParam);

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    public static extern nint GetForegroundWindow();

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(nint hWnd, out uint processId);

    [System.Runtime.InteropServices.DllImport("user32.dll", SetLastError = true)]
    public static extern uint SendInput(uint count, INPUT[] inputs, int size);

    [System.Runtime.InteropServices.StructLayout(System.Runtime.InteropServices.LayoutKind.Sequential)]
    public struct INPUT
    {
        public uint Type;
        public InputUnion U;
    }

    // Sized for the largest member (MOUSEINPUT) so Marshal.SizeOf<INPUT> matches the OS.
    [System.Runtime.InteropServices.StructLayout(System.Runtime.InteropServices.LayoutKind.Explicit)]
    public struct InputUnion
    {
        [System.Runtime.InteropServices.FieldOffset(0)] public KEYBDINPUT Keyboard;
        [System.Runtime.InteropServices.FieldOffset(0)] public MOUSEINPUT Mouse;
    }

    [System.Runtime.InteropServices.StructLayout(System.Runtime.InteropServices.LayoutKind.Sequential)]
    public struct KEYBDINPUT
    {
        public ushort VirtualKey;
        public ushort ScanCode;
        public uint Flags;
        public uint Time;
        public nint ExtraInfo;
    }

    [System.Runtime.InteropServices.StructLayout(System.Runtime.InteropServices.LayoutKind.Sequential)]
    public struct MOUSEINPUT
    {
        public int X;
        public int Y;
        public uint MouseData;
        public uint Flags;
        public uint Time;
        public nint ExtraInfo;
    }

    private const uint InputKeyboard = 1;
    private const uint KeyUp = 0x0002;
    private const uint ExtendedKey = 0x0001;

    public static INPUT Mouse(uint flags, int data, int x, int y) => new()
    {
        Type = 0,
        U = new InputUnion { Mouse = new MOUSEINPUT { X = x, Y = y, Flags = flags, MouseData = unchecked((uint)data) } },
    };

    public static INPUT Key(ushort virtualKey, bool up)
    {
        // Arrows, Home/End, Page Up/Down are extended keys.
        var extended = virtualKey is >= 0x21 and <= 0x28;
        return new INPUT
        {
            Type = InputKeyboard,
            U = new InputUnion
            {
                Keyboard = new KEYBDINPUT
                {
                    VirtualKey = virtualKey,
                    Flags = (up ? KeyUp : 0) | (extended ? ExtendedKey : 0),
                },
            },
        };
    }
}
