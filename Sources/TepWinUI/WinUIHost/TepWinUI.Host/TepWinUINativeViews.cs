using Microsoft.UI.Xaml;
using TepWinUI.Core;

namespace TepWinUI.Host;

/// <summary>
/// The app's own controls and whole pages in C#, for the <c>TepNativeViewRepresentable</c> views of
/// its Swift code. Register them once, before the first window opens (in <c>OnTepLaunched</c>);
/// they are then there in every window.
/// </summary>
public static class TepWinUINativeViews
{
    internal sealed record NativeView(UIElement Element, Action<IReadOnlyDictionary<string, string>> Update, Action Close);

    private static readonly Dictionary<string, Func<Action<string>, NativeView>> Kinds = new();

    /// <summary>
    /// Shows a <typeparamref name="TControl"/> for each view whose <c>nativeViewTypeName</c> is
    /// <paramref name="typeName"/>. All three functions are called on the UI thread.
    /// </summary>
    /// <param name="typeName">The Swift view's <c>nativeViewTypeName</c>: by default, its type's name.</param>
    /// <param name="make">
    /// Makes the control, once for as long as the view is shown. What it later gives to the action
    /// arrives in the Swift view's <c>nativeViewSent</c>. Call the action on the UI thread. It does
    /// nothing while the control is made or updated, or once the view is gone.
    /// </param>
    /// <param name="update">
    /// Shows the Swift view's <c>nativeViewData</c>: called after <paramref name="make"/>, and again
    /// each time that the data changes. It is the same control, so what a person typed in it stays.
    /// </param>
    /// <param name="close">The view is gone, or its window closed: stop timers and let go of files.</param>
    public static void Register<TControl>(
        string typeName,
        Func<Action<string>, TControl> make,
        Action<TControl, IReadOnlyDictionary<string, string>> update,
        Action<TControl>? close = null) where TControl : UIElement
    {
        Kinds[typeName] = send =>
        {
            var control = make(send);
            return new NativeView(control, data => update(control, data), () => close?.Invoke(control));
        };
    }

    internal static NativeView? Make(string typeName, Action<string> send) =>
        Kinds.TryGetValue(typeName, out var make) ? make(send) : null;
}

public sealed partial class TepWinUIRenderer
{
    private sealed class ShownNativeView(TepWinUINativeViews.NativeView view)
    {
        public TepWinUINativeViews.NativeView View { get; } = view;
        public IReadOnlyDictionary<string, string>? Data { get; set; }
    }

    private readonly Dictionary<ulong, ShownNativeView> _nativeViews = new();

    private UIElement? MakeNativeView(TepWinUIWidgetNode node, string typeName)
    {
        var handle = node.Handle;
        var view = TepWinUINativeViews.Make(typeName, message =>
        {
            if (!_isApplyingProperties && _nativeViews.ContainsKey(handle)) _events.SendTextChanged(handle, message);
        });
        if (view is null) return null;
        _nativeViews[handle] = new ShownNativeView(view);
        return view.Element;
    }

    /// <summary>Tells a native view its data, unless it already shows the same.</summary>
    private void SyncNativeView(TepWinUIWidgetNode node)
    {
        if (!_nativeViews.TryGetValue(node.Handle, out var shown)) return;
        var data = node.SafeNativeViewData;
        if (shown.Data is { } old && old.Count == data.Count &&
            data.All(entry => old.TryGetValue(entry.Key, out var value) && value == entry.Value)) return;
        shown.Data = data;
        shown.View.Update(data);
    }

    private void CloseNativeView(ulong handle)
    {
        if (_nativeViews.Remove(handle, out var shown)) shown.View.Close();
    }

    /// <summary>The window closed: Swift doesn't take its views away one by one.</summary>
    internal void CloseNativeViews()
    {
        foreach (var handle in _nativeViews.Keys.ToList()) CloseNativeView(handle);
    }
}
