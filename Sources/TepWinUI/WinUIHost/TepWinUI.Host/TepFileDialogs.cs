using System.Runtime.InteropServices;
using Microsoft.UI.Dispatching;
using Microsoft.Win32;
using TepWinUI.Core;

namespace TepWinUI.Host;

/// <summary>
/// The system's dialogs for files. Not <c>FileOpenPicker</c> and <c>FileSavePicker</c>: those show no
/// message, fail in an app that runs as administrator, and make an empty file before anything is saved.
/// </summary>
internal static class TepFileDialogs
{
    private static readonly object OneAtATime = new();

    /// <summary>Shows the dialog over a window, and gives the answer on the calling thread.</summary>
    public static void Show(nint owner, TepWinUIFileRequest request, Action<TepWinUIFileAnswer> answer)
    {
        var caller = DispatcherQueue.GetForCurrentThread();
        // The dialog runs a message loop until it closes. On the window's thread that would nest in
        // whatever XAML is doing now.
        var thread = new Thread(() =>
        {
            TepWinUIFileAnswer result;
            try
            {
                lock (OneAtATime) result = new TepWinUIFileAnswer(request.Id, Run(owner, request));
            }
            catch (Exception error)
            {
                result = new TepWinUIFileAnswer(request.Id, [], error.Message);
            }
            caller.TryEnqueue(() => answer(result));
        })
        {
            IsBackground = true,
            Name = "File dialog",
        };
        thread.SetApartmentState(ApartmentState.STA);
        thread.Start();
    }

    private static IReadOnlyList<string> Run(nint owner, TepWinUIFileRequest request)
    {
        var saves = request.Kind == "save";
        var dialog = (IFileDialog)Activator.CreateInstance(Type.GetTypeFromCLSID(saves ? SaveDialog : OpenDialog)!)!;
        try
        {
            dialog.GetOptions(out var options);
            options |= Options.ForceFileSystem | Options.PathMustExist | Options.NoChangeDirectory;
            if (saves) options |= Options.OverwritePrompt | Options.NoReadOnlyReturn;
            else options |= Options.FileMustExist;
            if (request.Kind == "folder") options |= Options.PickFolders;
            if (request.AllowsMultiple) options |= Options.AllowMultiSelect;
            dialog.SetOptions(options);

            var extensions = request.Kind == "folder" ? [] : request.Extensions(RegisteredTypes());
            if (extensions.Count > 0)
            {
                var patterns = string.Join(";", extensions.Select(extension => "*." + extension));
                // Windows puts the patterns after the name only if they are few.
                var name = extensions.Count > 4 ? patterns[..patterns.IndexOf(';')] + ", …" : patterns;
                dialog.SetFileTypes(1, [new FilterSpec { Name = name, Pattern = patterns }]);
                if (saves) dialog.SetDefaultExtension(extensions[0]);
            }
            if (request.SafeName is { Length: > 0 } fileName) dialog.SetFileName(fileName);
            if (request.ConfirmationLabel is { Length: > 0 } label) dialog.SetOkButtonLabel(label);
            if (request.Message is { Length: > 0 } message) dialog.SetTitle(message);
            if (request.PicksPhotos) dialog.SetDefaultFolder(Folder(Environment.GetFolderPath(Environment.SpecialFolder.MyPictures)));

            var shown = dialog.Show(owner);
            if (shown == Cancelled) return [];
            Marshal.ThrowExceptionForHR(shown);
            if (saves || !request.AllowsMultiple)
            {
                dialog.GetResult(out var item);
                return [PathOf(item)];
            }
            ((IFileOpenDialog)dialog).GetResults(out var items);
            items.GetCount(out var count);
            var paths = new List<string>();
            for (uint i = 0; i < count; i++)
            {
                items.GetItemAt(i, out var item);
                paths.Add(PathOf(item));
            }
            return paths;
        }
        finally
        {
            Marshal.FinalReleaseComObject(dialog);
        }
    }

    private static IEnumerable<(string, string)> RegisteredTypes()
    {
        foreach (var extension in Registry.ClassesRoot.GetSubKeyNames().Where(name => name.StartsWith('.')))
        {
            string? type;
            try
            {
                using var key = Registry.ClassesRoot.OpenSubKey(extension);
                type = key?.GetValue("Content Type") as string;
            }
            catch (System.Security.SecurityException)
            {
                continue;
            }
            if (!string.IsNullOrEmpty(type)) yield return (extension, type);
        }
    }

    private static string PathOf(IShellItem item)
    {
        item.GetDisplayName(FileSystemPath, out var path);
        return path;
    }

    private static IShellItem Folder(string path)
    {
        var id = typeof(IShellItem).GUID;
        SHCreateItemFromParsingName(path, null, ref id, out var item);
        return item;
    }

    private const int Cancelled = unchecked((int)0x800704C7);
    private const uint FileSystemPath = 0x80058000;
    private static readonly Guid OpenDialog = new("DC1C5A9C-E88A-4DDE-A5A1-60F82A20AEF7");
    private static readonly Guid SaveDialog = new("C0B4E2F3-BA21-4773-8DBA-335EC946EB8B");

    [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
    private static extern void SHCreateItemFromParsingName(
        string path, [MarshalAs(UnmanagedType.IUnknown)] object? context, ref Guid id, out IShellItem item);

    [Flags]
    private enum Options : uint
    {
        OverwritePrompt = 0x2,
        NoChangeDirectory = 0x8,
        PickFolders = 0x20,
        ForceFileSystem = 0x40,
        AllowMultiSelect = 0x200,
        PathMustExist = 0x800,
        FileMustExist = 0x1000,
        NoReadOnlyReturn = 0x8000,
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct FilterSpec
    {
        [MarshalAs(UnmanagedType.LPWStr)] public string Name;
        [MarshalAs(UnmanagedType.LPWStr)] public string Pattern;
    }

    // The methods stand in the order of the system's header; those not used here keep their places.
    [ComImport, Guid("42F85136-DB7E-439C-85F1-E4075D135FC8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IFileDialog
    {
        [PreserveSig] int Show(nint owner);
        void SetFileTypes(uint count, [MarshalAs(UnmanagedType.LPArray)] FilterSpec[] types);
        void SetFileTypeIndex(uint index);
        void GetFileTypeIndex(out uint index);
        void Advise(nint events, out uint cookie);
        void Unadvise(uint cookie);
        void SetOptions(Options options);
        void GetOptions(out Options options);
        void SetDefaultFolder(IShellItem folder);
        void SetFolder(IShellItem folder);
        void GetFolder(out IShellItem folder);
        void GetCurrentSelection(out IShellItem item);
        void SetFileName([MarshalAs(UnmanagedType.LPWStr)] string name);
        void GetFileName([MarshalAs(UnmanagedType.LPWStr)] out string name);
        void SetTitle([MarshalAs(UnmanagedType.LPWStr)] string title);
        void SetOkButtonLabel([MarshalAs(UnmanagedType.LPWStr)] string label);
        void SetFileNameLabel([MarshalAs(UnmanagedType.LPWStr)] string label);
        void GetResult(out IShellItem item);
        void AddPlace(IShellItem folder, int position);
        void SetDefaultExtension([MarshalAs(UnmanagedType.LPWStr)] string extension);
        void Close(int result);
        void SetClientGuid(ref Guid id);
        void ClearClientData();
        void SetFilter(nint filter);
    }

    // C# gives a COM interface no inherited methods, so the ones above appear again.
    [ComImport, Guid("D57C7288-D4AD-4768-BE02-9D969532D960"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IFileOpenDialog
    {
        [PreserveSig] int Show(nint owner);
        void SetFileTypes(uint count, nint types);
        void SetFileTypeIndex(uint index);
        void GetFileTypeIndex(out uint index);
        void Advise(nint events, out uint cookie);
        void Unadvise(uint cookie);
        void SetOptions(Options options);
        void GetOptions(out Options options);
        void SetDefaultFolder(IShellItem folder);
        void SetFolder(IShellItem folder);
        void GetFolder(out IShellItem folder);
        void GetCurrentSelection(out IShellItem item);
        void SetFileName([MarshalAs(UnmanagedType.LPWStr)] string name);
        void GetFileName([MarshalAs(UnmanagedType.LPWStr)] out string name);
        void SetTitle([MarshalAs(UnmanagedType.LPWStr)] string title);
        void SetOkButtonLabel([MarshalAs(UnmanagedType.LPWStr)] string label);
        void SetFileNameLabel([MarshalAs(UnmanagedType.LPWStr)] string label);
        void GetResult(out IShellItem item);
        void AddPlace(IShellItem folder, int position);
        void SetDefaultExtension([MarshalAs(UnmanagedType.LPWStr)] string extension);
        void Close(int result);
        void SetClientGuid(ref Guid id);
        void ClearClientData();
        void SetFilter(nint filter);
        void GetResults(out IShellItemArray items);
        void GetSelectedItems(out IShellItemArray items);
    }

    [ComImport, Guid("43826D1E-E718-42EE-BC55-A1E261C37BFE"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IShellItem
    {
        void BindToHandler(nint context, ref Guid handler, ref Guid id, out nint result);
        void GetParent(out IShellItem parent);
        void GetDisplayName(uint form, [MarshalAs(UnmanagedType.LPWStr)] out string name);
        void GetAttributes(uint mask, out uint attributes);
        void Compare(IShellItem other, uint hint, out int order);
    }

    [ComImport, Guid("B63EA76D-1F85-456F-A19C-48159EFA858B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IShellItemArray
    {
        void BindToHandler(nint context, ref Guid handler, ref Guid id, out nint result);
        void GetPropertyStore(int flags, ref Guid id, out nint store);
        void GetPropertyDescriptionList(nint key, ref Guid id, out nint list);
        void GetAttributes(int flags, uint mask, out uint attributes);
        void GetCount(out uint count);
        void GetItemAt(uint index, out IShellItem item);
        void EnumItems(out nint items);
    }
}
