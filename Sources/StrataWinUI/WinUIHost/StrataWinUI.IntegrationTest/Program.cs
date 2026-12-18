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

    [STAThread]
    private static int Main()
    {
        var store = new StrataWinUIStore();
        ulong sessionId = strata_demo_create_winui_session();
        Assert(sessionId > 0, $"Expected positive WinUI session ID, got {sessionId}");

        using (var bridge = new StrataWinUINativeBridge(sessionId, store))
        {
            bridge.SyncInitialTree();

            Assert(store.RootHandle is not null, "Root handle should be set after SyncInitialTree()");

            var textNode = FindNode(store, n => n.Kind == "text" && n.Text == "Count: 0");
            var buttonNode = FindNode(store, n => n.Kind == "button" && n.Title == "Increment");
            var textFieldNode = FindNode(store, n => n.Kind == "textField" && n.Placeholder == "Search");
            var pickerNode = FindNode(store, n => n.Kind == "picker" && n.Title == "Theme");
            var progressNode = FindNode(store, n => n.Kind == "progress");

            Assert(textNode is not null, "Initial Text('Count: 0') not found in live Swift tree");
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
        }

        Console.WriteLine("PASS: Live Swift StrataApp.dll <-> StrataWinUINativeBridge P/Invoke integration verified!");
        return 0;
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
