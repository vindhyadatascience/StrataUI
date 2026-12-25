using System.Runtime.CompilerServices;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Windows.System;

namespace TepWinUI.Host;

/// <summary>Properties that a modifier may set and later stop setting, and keyboard shortcuts.</summary>
public sealed partial class TepWinUIRenderer
{
    /// <summary>What an element's properties were before a modifier first set them.</summary>
    private static readonly ConditionalWeakTable<DependencyObject, Dictionary<DependencyProperty, object>> _beforeModifiers = new();

    /// <summary>
    /// Sets a property that a modifier gives a value, or, once it no longer does
    /// (<c>.frame(width: isWide ? 300 : nil)</c>), puts back what the element had before.
    /// A property no modifier has set is left alone: other code may own it.
    /// </summary>
    private static void SetOptional(DependencyObject element, DependencyProperty property, object? value)
    {
        if (value is not null)
        {
            var before = _beforeModifiers.GetOrCreateValue(element);
            if (!before.ContainsKey(property)) before[property] = element.ReadLocalValue(property);
            element.SetValue(property, value);
        }
        else if (_beforeModifiers.TryGetValue(element, out var before) && before.Remove(property, out var original))
        {
            if (original == DependencyProperty.UnsetValue) element.ClearValue(property);
            else element.SetValue(property, original);
        }
    }

    private static string? NonEmpty(string? text) => string.IsNullOrEmpty(text) ? null : text;

    /// <summary>
    /// The key a SwiftUI shortcut character stands for. Punctuation is by its place on a US
    /// keyboard, for which Windows has key codes but no names.
    /// </summary>
    internal static VirtualKey? KeyFor(char character) => char.ToUpperInvariant(character) switch
    {
        >= 'A' and <= 'Z' and var letter => VirtualKey.A + (letter - 'A'),
        >= '0' and <= '9' and var digit => VirtualKey.Number0 + (digit - '0'),
        '\r' or '\n' => VirtualKey.Enter,
        '\u001B' => VirtualKey.Escape,
        '\t' => VirtualKey.Tab,
        ' ' => VirtualKey.Space,
        '\u007F' or '\b' => VirtualKey.Back, // SwiftUI's .delete is the backspace key
        '\uF728' => VirtualKey.Delete,
        '\uF700' => VirtualKey.Up,
        '\uF701' => VirtualKey.Down,
        '\uF702' => VirtualKey.Left,
        '\uF703' => VirtualKey.Right,
        '\uF729' => VirtualKey.Home,
        '\uF72B' => VirtualKey.End,
        '\uF72C' => VirtualKey.PageUp,
        '\uF72D' => VirtualKey.PageDown,
        >= '\uF704' and <= '\uF71B' and var function => VirtualKey.F1 + (function - '\uF704'),
        ';' => (VirtualKey)186,
        '=' or '+' => (VirtualKey)187,
        ',' => (VirtualKey)188,
        '-' => (VirtualKey)189,
        '.' => (VirtualKey)190,
        '/' or '?' => (VirtualKey)191,
        '`' => (VirtualKey)192,
        '[' => (VirtualKey)219,
        '\\' => (VirtualKey)220,
        ']' => (VirtualKey)221,
        '\'' => (VirtualKey)222,
        _ => null,
    };

    private static void ApplyKeyboardAccelerator(UIElement element, string? key, IReadOnlyList<string>? modifiers)
    {
        element.KeyboardAccelerators.Clear();
        if (string.IsNullOrEmpty(key) || KeyFor(key[0]) is not { } vk) return;

        var mods = VirtualKeyModifiers.None;
        var names = "";
        foreach (var m in modifiers ?? Array.Empty<string>())
        {
            if (m == "Control") { mods |= VirtualKeyModifiers.Control; names += "Ctrl+"; }
            if (m == "Shift") { mods |= VirtualKeyModifiers.Shift; names += "Shift+"; }
            if (m == "Menu") { mods |= VirtualKeyModifiers.Menu; names += "Alt+"; }
        }
        element.KeyboardAccelerators.Add(new KeyboardAccelerator { Key = vk, Modifiers = mods });
        // Windows would show a punctuation key by its number, and a menu with one stops the app as it opens
        // unless the item has no tip of its own.
        var unnamed = (int)vk >= 186;
        if (element is MenuFlyoutItem item) SetOptional(item, MenuFlyoutItem.KeyboardAcceleratorTextOverrideProperty, unnamed ? names + key[0] : null);
        SetOptional(element, UIElement.KeyboardAcceleratorPlacementModeProperty, unnamed ? KeyboardAcceleratorPlacementMode.Hidden : null);
    }

    /// <summary>
    /// Ctrl+Shift+Z brings typing back in a focused text field, as Windows' own Ctrl+Y does there.
    /// The field keeps the key even with nothing to bring back, so a menu's Redo doesn't get it.
    /// </summary>
    private static void RedoWithShift(Control field) => field.PreviewKeyDown += (_, e) =>
    {
        static bool Down(VirtualKey key) =>
            Microsoft.UI.Input.InputKeyboardSource.GetKeyStateForCurrentThread(key).HasFlag(Windows.UI.Core.CoreVirtualKeyStates.Down);
        if (e.Key != VirtualKey.Z || e.OriginalSource is not TextBox box) return;
        if (!Down(VirtualKey.Control) || !Down(VirtualKey.Shift) || Down(VirtualKey.Menu)) return;
        if (box.CanRedo) box.Redo();
        e.Handled = true;
    };

    /// <summary>Text with SwiftUI's line ends; a text box ends its lines with a carriage return.</summary>
    // The text each field and Swift last agreed on: what the field reported, or was given.
    private readonly System.Runtime.CompilerServices.ConditionalWeakTable<Control, string> _agreedText = new();

    /// <summary>Tells Swift what was typed, unless it is the text Swift gave the field itself.</summary>
    private void ReportText(ulong handle, Control field, string text)
    {
        if (_isApplyingProperties || (_agreedText.TryGetValue(field, out var agreed) && agreed == text)) return;
        _agreedText.AddOrUpdate(field, text);
        _events.SendTextChanged(handle, text);
    }

    /// <summary>
    /// The text to put in a field, or null to leave it alone. WinUI reports typing a moment after
    /// the field shows it, so a field that differs from an unchanged Swift value holds typing Swift
    /// has yet to hear about, which an update must not undo.
    /// </summary>
    private string? TextToShow(Control field, string shown, string? wanted)
    {
        wanted ??= string.Empty;
        if (WithNewlines(wanted) == shown)
        {
            _agreedText.AddOrUpdate(field, shown);
            return null;
        }
        if (_agreedText.TryGetValue(field, out var agreed) && agreed == WithNewlines(wanted)) return null;
        _agreedText.AddOrUpdate(field, WithNewlines(wanted));
        return wanted;
    }

    /// <summary>The text field in a control's template.</summary>
    private static TextBox? FieldIn(DependencyObject control)
    {
        for (var i = 0; i < Microsoft.UI.Xaml.Media.VisualTreeHelper.GetChildrenCount(control); i++)
        {
            var child = Microsoft.UI.Xaml.Media.VisualTreeHelper.GetChild(control, i);
            if ((child as TextBox ?? FieldIn(child)) is { } field) return field;
        }
        return null;
    }

    private static string WithNewlines(string text) => text.Replace("\r\n", "\n").Replace('\r', '\n');
}
