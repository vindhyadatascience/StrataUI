using System.Runtime.InteropServices;
using StrataWinUI.Core;

namespace StrataWinUI.IntegrationTest;

/// <summary>
/// Live binary P/Invoke integration runner executed on the OS main thread (`[STAThread]`),
/// matching WinUI 3's DispatcherQueue main-thread contract.
/// Exercises real Swift-compiled `StrataApp.dll` <-> `StrataWinUINativeBridge` <-> `StrataWinUIStore`.
/// </summary>
internal static class Program
{
    [DllImport("StrataApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong strata_demo_create_winui_session();

    [DllImport("StrataApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern uint strata_winui_abi_version();

    [DllImport("StrataApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern nint strata_winui_drain_batch(ulong sessionId);

    [DllImport("StrataApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern nint strata_winui_dispatch_event(
        ulong sessionId,
        [MarshalAs(UnmanagedType.LPUTF8Str)] string eventJson
    );

    [DllImport("StrataApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern void strata_winui_destroy_session(ulong sessionId);

    private const string LoadOnWorkerFirstFlag = "--load-on-worker-first";

    [DllImport("kernel32.dll")]
    private static extern uint SetErrorMode(uint mode);

    [STAThread]
    private static int Main(string[] args)
    {
        // Fail fast instead of blocking on a Windows crash dialog if the native side ever traps.
        const uint SEM_FAILCRITICALERRORS = 0x0001, SEM_NOGPFAULTERRORBOX = 0x0002;
        SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX);

        if (args.Contains(LoadOnWorkerFirstFlag))
        {
            return RunLoadOnWorkerFirstScenario();
        }

        // Documented host contract: load the Swift DLL on the UI thread before anything else.
        StrataWinUINativeBridge.Preload();

        var store = new StrataWinUIStore();
        ulong sessionId = strata_demo_create_winui_session();
        Assert(sessionId > 0, $"Expected positive WinUI session ID, got {sessionId}");

        using (var bridge = new StrataWinUINativeBridge(sessionId, store))
        {
            using var wakeupEvent = new ManualResetEventSlim(false);
            bridge.RegisterWakeupCallback(() => wakeupEvent.Set());
            bridge.SyncInitialTree();

            Assert(store.RootHandle is not null, "Root handle should be set after SyncInitialTree()");

            var textNode = FindNode(store, n => n.Kind == "text" && n.Text == "Count: 0");
            var asyncTextNode = FindNode(store, n => n.Kind == "text" && n.Text == "Async: Loading...");
            var buttonNode = FindNode(store, n => n.Kind == "button" && n.Title == "Increment");
            var textFieldNode = FindNode(store, n => n.Kind == "textField" && n.Placeholder == "Search");
            var pickerNode = FindNode(store, n => n.Kind == "picker" && n.Title == "Theme");
            var progressNode = FindNode(store, n => n.Kind == "progress");

            Assert(textNode is not null, "Initial Text('Count: 0') not found in live Swift tree");
            Assert(asyncTextNode is not null, "Initial Text('Async: Loading...') not found in live Swift tree");
            Assert(buttonNode is not null, "Button('Increment') not found in live Swift tree");
            Assert(textFieldNode is not null, "TextField('Search') not found in live Swift tree");
            Assert(pickerNode is not null, "Picker('Theme') not found in live Swift tree");
            Assert(
                pickerNode!.Options is { Count: 3 } && pickerNode.SelectedIndex == 0,
                $"Expected Picker with 3 options and selectedIndex 0, got count={pickerNode.Options?.Count}, selected={pickerNode.SelectedIndex}"
            );
            Assert(
                progressNode is not null && progressNode.HasDoubleValue && Math.Abs(progressNode.DoubleValue - 0.0) < 1e-6,
                "Initial determinate ProgressView(value: 0, total: 10) mismatch"
            );

            // 0. Async .task regression (strata-0cf): with ZERO user input, wait for the host wake-up
            //    callback fired when Swift's `.task { await Task.sleep(...); asyncStatus = "Ready" }`
            //    resumes onto libdispatch's main queue, then call DrainPending() on the UI thread.
            var deadline = DateTime.UtcNow.AddSeconds(5);
            int wakeups = 0;
            while (store.Nodes[asyncTextNode!.Handle].Text != "Async: Ready" && DateTime.UtcNow < deadline)
            {
                var remaining = deadline - DateTime.UtcNow;
                if (remaining <= TimeSpan.Zero) break;
                if (wakeupEvent.Wait(remaining))
                {
                    wakeupEvent.Reset();
                    wakeups++;
                    bridge.DrainPending();
                }
            }
            Assert(
                store.Nodes[asyncTextNode.Handle].Text == "Async: Ready",
                $"Async .task did not update WinUI store without user input; got '{store.Nodes[asyncTextNode.Handle].Text}'"
            );
            Assert(
                wakeups >= 1 && wakeups <= 20,
                $"Expected event-driven wake-ups without spinning (1..20), observed {wakeups}"
            );

            // 1. Click Increment twice across live P/Invoke -> Swift Reconciler -> WinUI Store diff
            bridge.SendClick(buttonNode!.Handle);
            Assert(
                store.Nodes[textNode!.Handle].Text == "Count: 1",
                $"Expected 'Count: 1', got '{store.Nodes[textNode.Handle].Text}'"
            );
            Assert(
                Math.Abs(store.Nodes[progressNode!.Handle].DoubleValue - 1.0) < 1e-6,
                $"Expected progress doubleValue 1.0, got {store.Nodes[progressNode.Handle].DoubleValue}"
            );

            bridge.SendClick(buttonNode.Handle);
            Assert(
                store.Nodes[textNode.Handle].Text == "Count: 2",
                $"Expected 'Count: 2', got '{store.Nodes[textNode.Handle].Text}'"
            );
            Assert(
                Math.Abs(store.Nodes[progressNode.Handle].DoubleValue - 2.0) < 1e-6,
                $"Expected progress doubleValue 2.0, got {store.Nodes[progressNode.Handle].DoubleValue}"
            );

            // 2. Two-way TextField update across P/Invoke
            bridge.SendTextChanged(textFieldNode!.Handle, "StrataUI Live");
            Assert(
                store.Nodes[textFieldNode.Handle].Text == "StrataUI Live",
                $"Expected TextField text 'StrataUI Live', got '{store.Nodes[textFieldNode.Handle].Text}'"
            );

            // 3. Picker selection change across P/Invoke
            bridge.SendSelectionChanged(pickerNode.Handle, 2);
            Assert(
                store.Nodes[pickerNode.Handle].SelectedIndex == 2,
                $"Expected Picker selectedIndex 2, got {store.Nodes[pickerNode.Handle].SelectedIndex}"
            );

            // 3b. Live ColorScheme sync across P/Invoke (dark -> light)
            bridge.SetColorScheme(true);
            bridge.SetColorScheme(false);

            // 4. Off-UI-thread calls must fail cleanly instead of crashing the process.
            var clickJson = $"{{\"type\":\"click\",\"handle\":{buttonNode.Handle}}}";
            nint workerDrain = 1, workerDiff = 1;
            ulong workerSession = 1;
            Exception? bridgeError = null;
            RunOnWorker(() =>
            {
                workerDrain = strata_winui_drain_batch(sessionId);
                workerDiff = strata_winui_dispatch_event(sessionId, clickJson);
                strata_winui_destroy_session(sessionId); // must be a no-op off-thread
                workerSession = strata_demo_create_winui_session();
                try { bridge.SendClick(buttonNode.Handle); }
                catch (InvalidOperationException ex) { bridgeError = ex; }
            });
            Assert(workerDrain == nint.Zero, "drain_batch from a worker thread should return NULL");
            Assert(workerDiff == nint.Zero, "dispatch_event from a worker thread should return NULL");
            Assert(workerSession == 0, $"create_session from a worker thread should return 0, got {workerSession}");
            Assert(bridgeError is not null, "Bridge call from a worker thread should throw InvalidOperationException");

            // 5. The session survives the rejected worker calls and still works on the UI thread.
            Assert(
                store.Nodes[textNode.Handle].Text == "Count: 2",
                $"Worker-thread click must not have applied; expected 'Count: 2', got '{store.Nodes[textNode.Handle].Text}'"
            );
            bridge.SendClick(buttonNode.Handle);
            Assert(
                store.Nodes[textNode.Handle].Text == "Count: 3",
                $"Expected 'Count: 3' after UI-thread click, got '{store.Nodes[textNode.Handle].Text}'"
            );
        }

        // 6. Regression: a host that loads the DLL on a worker thread first used to crash the whole
        //    process (0xC000001D Illegal Instruction) on its next UI-thread call. Load order is
        //    per-process, so run that scenario in a child process.
        RunChildScenario(LoadOnWorkerFirstFlag);

        Console.WriteLine("PASS: Live Swift StrataApp.dll <-> StrataWinUINativeBridge P/Invoke integration verified!");
        return 0;
    }

    /// Child-process scenario: the DLL is first loaded on a worker thread, so the Swift runtime
    /// treats that worker as its main thread. UI-thread calls must now be rejected cleanly.
    private static int RunLoadOnWorkerFirstScenario()
    {
        uint workerAbi = 0;
        RunOnWorker(() => workerAbi = strata_winui_abi_version());
        Assert(workerAbi == StrataWinUINativeBridge.ExpectedAbiVersion, $"Worker-thread ABI probe returned {workerAbi}");

        ulong sessionId = strata_demo_create_winui_session();
        Assert(sessionId == 0, $"create_session after a worker-thread load should return 0, got {sessionId}");
        Assert(strata_winui_drain_batch(1) == nint.Zero, "drain_batch after a worker-thread load should return NULL");

        Console.WriteLine("PASS (child): worker-first DLL load is rejected cleanly instead of crashing.");
        return 0;
    }

    private static void RunChildScenario(string flag)
    {
        var self = Environment.ProcessPath
            ?? throw new InvalidOperationException("Cannot locate the integration test executable");
        var psi = new System.Diagnostics.ProcessStartInfo(self, flag)
        {
            UseShellExecute = false,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
        };
        if (self.EndsWith("dotnet.exe", StringComparison.OrdinalIgnoreCase) ||
            self.EndsWith("dotnet", StringComparison.Ordinal))
        {
            psi.ArgumentList.Clear();
            psi.Arguments = $"\"{typeof(Program).Assembly.Location}\" {flag}";
        }
        using var child = System.Diagnostics.Process.Start(psi)
            ?? throw new InvalidOperationException("Failed to start child scenario");
        var stdout = child.StandardOutput.ReadToEndAsync();
        var stderr = child.StandardError.ReadToEndAsync();
        if (!child.WaitForExit(60_000))
        {
            child.Kill(entireProcessTree: true);
            throw new InvalidOperationException($"Child scenario {flag} timed out");
        }
        Console.Write(stdout.Result);
        Console.Error.Write(stderr.Result);
        Assert(
            child.ExitCode == 0,
            $"Child scenario {flag} exited with 0x{child.ExitCode:X8} (0xC000001D = Swift runtime trap)"
        );
    }

    private static void RunOnWorker(Action action)
    {
        Exception? error = null;
        var worker = new Thread(() =>
        {
            try { action(); }
            catch (Exception ex) { error = ex; }
        });
        worker.Start();
        worker.Join();
        if (error is not null)
        {
            throw new InvalidOperationException("Worker-thread action failed", error);
        }
    }

    private static StrataWinUIWidgetNode? FindNode(
        StrataWinUIStore store,
        Func<StrataWinUIWidgetNode, bool> predicate
    ) => store.Nodes.Values.FirstOrDefault(predicate);

    private static void Assert(bool condition, string message)
    {
        if (!condition)
        {
            throw new InvalidOperationException($"StrataWinUI live integration assertion failed: {message}");
        }
    }
}
