using System.Runtime.InteropServices;
using System.Runtime.InteropServices.WindowsRuntime;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media.Imaging;

namespace TepWinUI.Host;

/// <summary>
/// The program's own icon (its project's <c>ApplicationIcon</c>) on the window: in the title bar,
/// on the taskbar and in Alt+Tab. WinUI gives a window none of its own. A program without an icon
/// has only its title.
/// </summary>
public sealed partial class TepWinUIWindow
{
    /// <summary>Where the C# compiler puts <c>ApplicationIcon</c>.</summary>
    private const int ProgramIcon = 32512;
    private const double TitleIconSize = 16;

    private double _titleIconScale;

    /// <summary>The title bar's icon. Decorative: the title beside it says the same.</summary>
    internal Image TitleIcon { get; } = new() { Width = TitleIconSize, Height = TitleIconSize, Visibility = Visibility.Collapsed };

    private void ShowProgramIcon()
    {
        Microsoft.UI.Xaml.Automation.AutomationProperties.SetAccessibilityView(TitleIcon, Microsoft.UI.Xaml.Automation.Peers.AccessibilityView.Raw);
        // The taskbar's size at up to 200% scaling. Windows keeps using the icon, so it isn't destroyed.
        var large = LoadIcon(64);
        if (large == 0) return;
        AppWindow.SetIcon(Microsoft.UI.Win32Interop.GetIconIdFromIcon(large));
        TitleIcon.Loaded += (_, _) =>
        {
            DrawTitleIcon();
            // Another monitor may need another size.
            TitleIcon.XamlRoot.Changed += (_, _) => DrawTitleIcon();
        };
        TitleIcon.Visibility = Visibility.Visible;
    }

    private void DrawTitleIcon()
    {
        if (TitleIcon.XamlRoot?.RasterizationScale is not { } scale || scale == _titleIconScale) return;
        _titleIconScale = scale;
        var size = (int)Math.Round(TitleIconSize * scale);
        var icon = LoadIcon(size);
        if (icon == 0) return;
        if (Pixels(icon, size) is { } pixels)
        {
            var bitmap = new WriteableBitmap(size, size);
            pixels.CopyTo(bitmap.PixelBuffer);
            TitleIcon.Source = bitmap;
        }
        DestroyIcon(icon);
    }

    private static nint LoadIcon(int size) => LoadImage(GetModuleHandle(null), ProgramIcon, 1 /* IMAGE_ICON */, size, size, 0);

    /// <summary>The icon as WinUI takes pictures: premultiplied BGRA, top row first.</summary>
    private static byte[]? Pixels(nint icon, int size)
    {
        if (!GetIconInfo(icon, out var info)) return null;
        var screen = GetDC(0);
        try
        {
            var header = new BitmapHeader { Size = 40, Width = size, Height = -size, Planes = 1, BitCount = 32 };
            var pixels = new byte[size * size * 4];
            if (GetDIBits(screen, info.Color, 0, (uint)size, pixels, ref header, 0) == 0) return null;
            for (var i = 0; i < pixels.Length; i += 4)
            {
                for (var channel = 0; channel < 3; channel++) pixels[i + channel] = (byte)(pixels[i + channel] * pixels[i + 3] / 255);
            }
            return pixels;
        }
        finally
        {
            ReleaseDC(0, screen);
            DeleteObject(info.Color);
            DeleteObject(info.Mask);
        }
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct IconInfo { public int IsIcon, X, Y; public nint Mask, Color; }

    [StructLayout(LayoutKind.Sequential)]
    private struct BitmapHeader
    {
        public int Size, Width, Height;
        public short Planes, BitCount;
        public int Compression, ImageSize, XPixelsPerMeter, YPixelsPerMeter, ColorsUsed, ColorsImportant;
    }

    [DllImport("kernel32", CharSet = CharSet.Unicode)] private static extern nint GetModuleHandle(string? name);
    [DllImport("user32", EntryPoint = "LoadImageW")] private static extern nint LoadImage(nint module, nint name, uint type, int width, int height, uint load);
    [DllImport("user32")] private static extern bool GetIconInfo(nint icon, out IconInfo info);
    [DllImport("user32")] private static extern bool DestroyIcon(nint icon);
    [DllImport("user32")] private static extern nint GetDC(nint window);
    [DllImport("user32")] private static extern int ReleaseDC(nint window, nint context);
    [DllImport("gdi32")] private static extern int GetDIBits(nint context, nint bitmap, uint start, uint lines, byte[] bits, ref BitmapHeader header, uint usage);
    [DllImport("gdi32")] private static extern bool DeleteObject(nint handle);
}
