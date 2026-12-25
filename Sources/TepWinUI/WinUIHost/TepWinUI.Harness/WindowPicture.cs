using System.Runtime.InteropServices;
using Microsoft.UI.Xaml;

namespace TepWinUI.Harness;

/// <summary>
/// A window's content as it is on the screen, also when another window covers it. A RenderTargetBitmap
/// leaves out what only the compositor draws.
/// </summary>
internal sealed class WindowPicture
{
    private readonly int[] _pixels;
    private readonly int _width;

    private WindowPicture(int[] pixels, int width) => (_pixels, _width) = (pixels, width);

    /// <summary>The color at a pixel of the content, as 0xRRGGBB.</summary>
    public int At(double x, double y)
    {
        var i = (int)y * _width + (int)x;
        return x >= 0 && x < _width && i >= 0 && i < _pixels.Length ? _pixels[i] & 0xFFFFFF : -1;
    }

    /// <summary>For a look at it: as a bitmap file.</summary>
    public void Save(string path)
    {
        using var file = new BinaryWriter(File.Create(path));
        var (height, size) = (_pixels.Length / _width, _pixels.Length * 4);
        file.Write((ushort)0x4D42);
        foreach (var value in new[] { 54 + size, 0, 54, 40, _width, -height, 1 | 32 << 16, 0, size, 0, 0, 0, 0 }) file.Write(value);
        file.Write(MemoryMarshal.AsBytes(_pixels.AsSpan()));
    }

    public static WindowPicture Of(Window window)
    {
        var handle = WinRT.Interop.WindowNative.GetWindowHandle(window);
        var (width, height) = (window.AppWindow.ClientSize.Width, window.AppWindow.ClientSize.Height);
        var pixels = new int[width * height];
        var header = new[] { 40, width, -height, 1 | 32 << 16, 0, 0, 0, 0, 0, 0 }; // rows from the top, 32 bits each
        var screen = GetDC(handle);
        var memory = CreateCompatibleDC(screen);
        var bitmap = CreateCompatibleBitmap(screen, width, height);
        var before = SelectObject(memory, bitmap);
        PrintWindow(handle, memory, 3); // the content, with what the compositor draws
        SelectObject(memory, before);
        GetDIBits(memory, bitmap, 0, (uint)height, pixels, header, 0);
        DeleteObject(bitmap);
        DeleteDC(memory);
        ReleaseDC(handle, screen);
        return new(pixels, width);
    }

    [DllImport("user32.dll")] private static extern bool PrintWindow(nint window, nint dc, uint flags);
    [DllImport("user32.dll")] private static extern nint GetDC(nint window);
    [DllImport("user32.dll")] private static extern int ReleaseDC(nint window, nint dc);
    [DllImport("gdi32.dll")] private static extern nint CreateCompatibleDC(nint dc);
    [DllImport("gdi32.dll")] private static extern nint CreateCompatibleBitmap(nint dc, int width, int height);
    [DllImport("gdi32.dll")] private static extern nint SelectObject(nint dc, nint item);
    [DllImport("gdi32.dll")] private static extern bool DeleteObject(nint item);
    [DllImport("gdi32.dll")] private static extern bool DeleteDC(nint dc);
    [DllImport("gdi32.dll")] private static extern int GetDIBits(nint dc, nint bitmap, uint first, uint count, int[] pixels, int[] header, uint usage);
}
