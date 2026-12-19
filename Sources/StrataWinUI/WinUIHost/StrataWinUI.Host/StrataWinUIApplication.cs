using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Markup;
using Microsoft.UI.Xaml.XamlTypeInfo;
using StrataWinUI.Core;

namespace StrataWinUI.Host;

/// <summary>
/// Base class for a code-only WinUI 3 app (no App.xaml) that hosts Swift StrataUI sessions.
/// It supplies what the XAML compiler would otherwise generate and what every Strata host needs:
/// <list type="bullet">
/// <item>WinUI's control metadata (<see cref="IXamlMetadataProvider"/>); without it the framework
/// cannot resolve control types and startup fails.</item>
/// <item>The Fluent control styles (<see cref="XamlControlsResources"/>), which Strata's renderer
/// looks up (for example AccentButtonStyle).</item>
/// <item>The documented load order: <c>StrataApp.dll</c> is loaded on the UI thread before any
/// session is created (see <see cref="StrataWinUINativeBridge.Preload"/>).</item>
/// </list>
/// Start it from <c>Main</c> with <see cref="Application.Start"/>, and build the app with
/// <c>DISABLE_XAML_GENERATED_MAIN</c>, an app.manifest declaring Windows 10/11 and PerMonitorV2,
/// and Windows App SDK 1.8 or later. Examples/WinUIDemo is a complete example.
/// </summary>
public abstract class StrataWinUIApplication : Application, IXamlMetadataProvider
{
    // Created on first lookup, as XAML-generated apps do: a field initializer would run before the
    // Application base constructor and create a WinUI object before the Application exists.
    private XamlControlsXamlMetaDataProvider? _xamlMetadata;
    private XamlControlsXamlMetaDataProvider XamlMetadata => _xamlMetadata ??= new();

    public IXamlType GetXamlType(Type type) => XamlMetadata.GetXamlType(type);
    public IXamlType GetXamlType(string fullName) => XamlMetadata.GetXamlType(fullName);
    public XmlnsDefinition[] GetXmlnsDefinitions() => XamlMetadata.GetXmlnsDefinitions();

    protected sealed override void OnLaunched(LaunchActivatedEventArgs args)
    {
        Resources.MergedDictionaries.Add(new XamlControlsResources());
        StrataWinUINativeBridge.Preload();
        OnStrataLaunched(args);
    }

    /// <summary>Called once WinUI resources are loaded and <c>StrataApp.dll</c> is preloaded.</summary>
    protected abstract void OnStrataLaunched(LaunchActivatedEventArgs args);

    /// <summary>
    /// Opens a window on a Swift session created by one of <c>StrataApp.dll</c>'s exported
    /// <c>strata_*_create_winui_session</c> functions. The window owns the session: closing it
    /// disposes the bridge, which destroys the Swift session. Call <see cref="Window.Activate"/>
    /// on the result to show it.
    /// </summary>
    /// <param name="beforeInitialSync">Runs after the window exists and before the first tree
    /// sync, e.g. to subscribe to <see cref="StrataWinUIRenderer.UnsupportedNodeRendered"/>.</param>
    /// <exception cref="InvalidOperationException">The session id is 0 (creation failed).</exception>
    public static StrataWinUIWindow OpenSessionWindow(
        string title, ulong sessionId, Action<StrataWinUIWindow>? beforeInitialSync = null)
    {
        if (sessionId == 0)
        {
            throw new InvalidOperationException(
                "Swift session creation returned 0. Create sessions on the UI thread after Preload(); " +
                "StrataApp.dll writes the reason to stderr.");
        }

        var store = new StrataWinUIStore();
        var bridge = new StrataWinUINativeBridge(sessionId, store);
        var window = new StrataWinUIWindow(title, store, bridge);
        window.Closed += (_, _) => bridge.Dispose();
        beforeInitialSync?.Invoke(window);
        bridge.SyncInitialTree(); // after the window: the renderer subscribes to store events
        return window;
    }
}
