using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using Windows.Graphics.Effects;
using WinRT;

namespace TepWinUI.Host;

/// <summary>One of Direct2D's effects for the compositor, which takes only descriptions of them.</summary>
[WinRTExposedType(typeof(D2DEffectInterfaces))]
internal sealed class D2DEffect(Guid id, object[] properties, params IGraphicsEffectSource[] sources) : IGraphicsEffect, IGraphicsEffectSource
{
    public string Name { get; set; } = string.Empty;
    public Guid Id => id;
    public object[] Properties => properties;
    public IGraphicsEffectSource[] Sources => sources;

    /// <summary>The radius is the standard deviation.</summary>
    public static IGraphicsEffectSource Blur(double radius, IGraphicsEffectSource source) =>
        radius < 0.01 ? source : new D2DEffect(new("1FEB6D69-2FE6-4AC9-8C58-1D7F93E7A6A5"), [(float)Math.Min(radius, 250), 1u, 0u], source);

    /// <summary>
    /// Four rows for red, green, blue and opacity: the parts of the old ones, then what is added. The colors
    /// aren't multiplied by the opacity, and stay between 0 and 1.
    /// </summary>
    public static D2DEffect Matrix(IReadOnlyList<double> rows, IGraphicsEffectSource source)
    {
        var cells = new float[20]; // Direct2D has a row for each old one
        for (var i = 0; i < 20; i++) cells[i] = (float)rows[i % 4 * 5 + i / 4];
        return new(new("921F03D6-641C-47DF-852D-B4BB6153AE11"), [cells, 1u, true], source);
    }

    public static D2DEffect Offset(double x, double y, IGraphicsEffectSource source) =>
        new(new("6AA97485-6354-4CFC-908C-E4A74F62C96C"), [1u, 0u, new[] { 1f, 0f, 0f, 1f, (float)x, (float)y }, 0f], source);

    /// <summary>Puts one picture on another by their opacities.</summary>
    public static D2DEffect Composite(uint mode, IGraphicsEffectSource below, IGraphicsEffectSource above) =>
        new(new("48FC9F51-F6AC-48F1-8B58-3B28AC46F76D"), [mode], below, above);

    /// <summary>Mixes the colors of one picture with those below it.</summary>
    public static D2DEffect Blend(uint mode, IGraphicsEffectSource below, IGraphicsEffectSource above) =>
        new(new("81C5B77B-13F8-4CDD-AD20-C890547AC65D"), [mode], below, above);
}

/// <summary>
/// IGraphicsEffectD2D1Interop isn't in the projection, so its table is made here: which effect it is, and
/// its properties and sources.
/// </summary>
internal sealed unsafe class D2DEffectInterfaces : IWinRTExposedTypeDetails
{
    private static readonly Guid PropertyValue = new("4BD682DD-7554-40E9-9A9B-82654EDE7E62");
    private static readonly Guid Source = new("2D8F9DDC-4339-4EB9-9216-F9DEB75658A2");
    private const int InvalidArgument = unchecked((int)0x80070057);
    private static readonly nint Table = MakeTable();

    public ComWrappers.ComInterfaceEntry[] GetExposedInterfaces() =>
    [
        new() { IID = ABI.Windows.Graphics.Effects.IGraphicsEffectMethods.IID, Vtable = ABI.Windows.Graphics.Effects.IGraphicsEffectMethods.AbiToProjectionVftablePtr },
        new() { IID = ABI.Windows.Graphics.Effects.IGraphicsEffectSourceMethods.IID, Vtable = ABI.Windows.Graphics.Effects.IGraphicsEffectSourceMethods.AbiToProjectionVftablePtr },
        new() { IID = new("2FC57384-A068-44D7-A331-30982FCF7177"), Vtable = Table },
    ];

    private static nint MakeTable()
    {
        var table = (nint*)RuntimeHelpers.AllocateTypeAssociatedMemory(typeof(D2DEffectInterfaces), sizeof(nint) * 9);
        ComWrappers.GetIUnknownImpl(out table[0], out table[1], out table[2]);
        table[3] = (nint)(delegate* unmanaged[Stdcall]<nint, Guid*, int>)&GetEffectId;
        table[4] = (nint)(delegate* unmanaged[Stdcall]<nint, char*, uint*, uint*, int>)&GetNamedPropertyMapping;
        table[5] = (nint)(delegate* unmanaged[Stdcall]<nint, uint*, int>)&GetPropertyCount;
        table[6] = (nint)(delegate* unmanaged[Stdcall]<nint, uint, nint*, int>)&GetProperty;
        table[7] = (nint)(delegate* unmanaged[Stdcall]<nint, uint, nint*, int>)&GetSource;
        table[8] = (nint)(delegate* unmanaged[Stdcall]<nint, uint*, int>)&GetSourceCount;
        return (nint)table;
    }

    private static D2DEffect Effect(nint self) => ComWrappers.ComInterfaceDispatch.GetInstance<D2DEffect>((ComWrappers.ComInterfaceDispatch*)self);

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvStdcall)])]
    private static int GetEffectId(nint self, Guid* id) { *id = Effect(self).Id; return 0; }

    /// <summary>Only an effect with properties that move needs names for them.</summary>
    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvStdcall)])]
    private static int GetNamedPropertyMapping(nint self, char* name, uint* index, uint* mapping) => InvalidArgument;

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvStdcall)])]
    private static int GetPropertyCount(nint self, uint* count) { *count = (uint)Effect(self).Properties.Length; return 0; }

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvStdcall)])]
    private static int GetSourceCount(nint self, uint* count) { *count = (uint)Effect(self).Sources.Length; return 0; }

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvStdcall)])]
    private static int GetProperty(nint self, uint index, nint* value) => Pointer(Effect(self).Properties, index, PropertyValue, value);

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvStdcall)])]
    private static int GetSource(nint self, uint index, nint* source) => Pointer(Effect(self).Sources, index, Source, source);

    private static int Pointer(object[] all, uint index, Guid type, nint* result)
    {
        *result = 0;
        if (index >= all.Length) return InvalidArgument;
        try
        {
            var inspectable = MarshalInspectable<object>.FromManaged(all[index]);
            try { return Marshal.QueryInterface(inspectable, in type, out *result); }
            finally { Marshal.Release(inspectable); }
        }
        catch (Exception error) { return error.HResult; } // it can't go on into the compositor
    }
}
