import StrataCore

#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
#endif

/// Native Linux desktop application host built on `AdwApplication` + `AdwApplicationWindow`.
///
/// Mounts any `StrataCore.View` (including `StrataAdaptive.AdaptiveShell`) into a real
/// GNOME / libadwaita window and runs the GLib event loop.
@MainActor
public final class GTK4AppHost {
    public let applicationID: String
    public let title: String
    public let defaultWidth: Int
    public let defaultHeight: Int

    public init(
        applicationID: String = "dev.strataui.app",
        title: String = "StrataUI",
        defaultWidth: Int = 960,
        defaultHeight: Int = 640
    ) {
        self.applicationID = applicationID
        self.title = title
        self.defaultWidth = defaultWidth
        self.defaultHeight = defaultHeight
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    /// Runs the native `AdwApplication` loop and presents `rootView` inside an `AdwApplicationWindow`.
    @discardableResult
    public func run<Root: View>(@ViewBuilder rootView: @escaping @MainActor () -> Root) -> Int32 {
        guard let app = strata_adw_app_new(applicationID) else {
            return 1
        }

        final class ActivationBox {
            let activate: @MainActor () -> Void
            init(_ activate: @escaping @MainActor () -> Void) { self.activate = activate }
        }

        var retainedReconciler: Reconciler?
        var retainedBackend: GTK4AdwaitaBackend?

        let box = ActivationBox {
            let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
            let reconciler = Reconciler(backend: backend)
            let window = strata_adw_window_new(app, self.title, Int32(self.defaultWidth), Int32(self.defaultHeight))

            backend.onRootChanged = { rootPtr in
                strata_adw_window_set_content(window, rootPtr)
            }

            reconciler.mount(rootView())
            strata_window_present(window)

            retainedBackend = backend
            retainedReconciler = reconciler
            _ = (retainedBackend, retainedReconciler)
        }

        let rawBox = Unmanaged.passRetained(box).toOpaque()
        _ = strata_adw_app_connect_activate(app, { raw in
            guard let raw else { return }
            let box = Unmanaged<ActivationBox>.fromOpaque(raw).takeUnretainedValue()
            MainActor.assumeIsolated {
                box.activate()
            }
        }, rawBox)

        let exitCode = strata_adw_app_run(app)
        Unmanaged<ActivationBox>.fromOpaque(rawBox).release()
        return exitCode
    }
    #endif
}
