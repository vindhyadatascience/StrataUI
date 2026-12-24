using System.Runtime.InteropServices;
using System.Text;

namespace TepWinUI.Harness;

/// <summary>The system's file dialog over a window, used the way a person would.</summary>
internal sealed class SystemFileDialog
{
    private readonly nint _window;
    private readonly nint _name;

    private SystemFileDialog(nint window, nint name) => (_window, _name) = (window, name);

    public static async Task<SystemFileDialog> WaitAsync(nint owner)
    {
        for (var i = 0; i < 100; i++)
        {
            await Task.Delay(100);
            nint found = 0, name = 0;
            EnumWindows((window, _) =>
            {
                if (GetWindow(window, OwnerOf) != owner || !IsWindowVisible(window) || ClassOf(window) != "#32770") return true;
                found = window;
                return false;
            }, 0);
            if (found == 0) continue;
            // The name's box has one number in a dialog that opens, and another in one that saves.
            EnumChildWindows(found, (child, _) =>
            {
                if (ClassOf(child) == "Edit" && GetDlgCtrlID(child) is 1148 or 1001) name = child;
                return name == 0;
            }, 0);
            if (name == 0) continue;
            await Task.Delay(300); // It fills in the name after it shows.
            return new SystemFileDialog(found, name);
        }
        throw new TimeoutException("The file dialog did not open.");
    }

    public string Title => TextOf(_window);
    public string AcceptLabel => TextOf(GetDlgItem(_window, Accept));
    public string FileName => TextOf(_name);

    public Task AcceptAsync(string name)
    {
        // As typing does: a dialog that saves keeps its own name if the box's text is only set.
        SendMessage(_name, Select, 0, -1);
        SendMessage(_name, ReplaceSelection, 1, name);
        if (FileName != name) throw new InvalidOperationException($"The file dialog has the name '{FileName}', not '{name}'.");
        return PressAsync(Accept);
    }

    public Task CancelAsync() => PressAsync(Cancel);

    private async Task PressAsync(int button)
    {
        PostMessage(_window, Command, button, GetDlgItem(_window, button));
        for (var i = 0; i < 50 && IsWindow(_window); i++) await Task.Delay(100);
        if (!IsWindow(_window)) return;
        PostMessage(_window, Command, Cancel, 0);
        throw new TimeoutException("The file dialog did not close.");
    }

    private static string ClassOf(nint window)
    {
        var text = new StringBuilder(64);
        GetClassName(window, text, text.Capacity);
        return text.ToString();
    }

    private static string TextOf(nint window)
    {
        var text = new StringBuilder(512);
        SendMessage(window, GetText, text.Capacity, text);
        return text.ToString();
    }

    private const int Accept = 1, Cancel = 2;
    private const uint OwnerOf = 4, Select = 0x00B1, ReplaceSelection = 0x00C2, GetText = 0x000D, Command = 0x0111;

    private delegate bool WindowCallback(nint window, nint state);
    [DllImport("user32.dll")] private static extern bool EnumWindows(WindowCallback callback, nint state);
    [DllImport("user32.dll")] private static extern bool EnumChildWindows(nint parent, WindowCallback callback, nint state);
    [DllImport("user32.dll")] private static extern nint GetWindow(nint window, uint which);
    [DllImport("user32.dll")] private static extern bool IsWindowVisible(nint window);
    [DllImport("user32.dll")] private static extern bool IsWindow(nint window);
    [DllImport("user32.dll")] private static extern int GetDlgCtrlID(nint window);
    [DllImport("user32.dll")] private static extern nint GetDlgItem(nint window, int id);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetClassName(nint window, StringBuilder text, int size);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern nint SendMessage(nint window, uint message, nint size, StringBuilder text);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern nint SendMessage(nint window, uint message, nint undoable, string text);
    [DllImport("user32.dll")] private static extern nint SendMessage(nint window, uint message, nint first, nint second);
    [DllImport("user32.dll")] private static extern bool PostMessage(nint window, uint message, nint first, nint second);
}
