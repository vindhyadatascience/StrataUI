import StrataCore

#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita

private final class GTKActivationBox {
    let activate: @MainActor () -> Void
    init(_ activate: @escaping @MainActor () -> Void) { self.activate = activate }
}

/// Observes `AdwStyleManager`'s `notify::dark` signal and forwards live GNOME / XDG Desktop
/// Portal dark-mode changes into a `StrataCore.Reconciler`.
@MainActor
public final class GTK4ColorSchemeObserver {
    private final class Box {
        weak var reconciler: Reconciler?
        init(_ reconciler: Reconciler) { self.reconciler = reconciler }
    }

    private nonisolated(unsafe) var handlerID: UInt = 0
    private nonisolated(unsafe) var retainedBox: Unmanaged<Box>?

    public init(reconciler: Reconciler) {
        let initialDark = strata_adw_style_manager_get_dark() != 0
        reconciler.setColorScheme(initialDark ? .dark : .light)

        let box = Box(reconciler)
        let retained = Unmanaged.passRetained(box)
        self.retainedBox = retained
        self.handlerID = UInt(strata_adw_style_manager_connect_dark({ raw, isDark in
            guard let raw else { return }
            let box = Unmanaged<Box>.fromOpaque(raw).takeUnretainedValue()
            let dark = isDark != 0
            MainActor.assumeIsolated {
                box.reconciler?.setColorScheme(dark ? .dark : .light)
            }
        }, retained.toOpaque()))
    }

    public func stop() {
        if handlerID != 0 {
            strata_adw_style_manager_disconnect(gulong(handlerID))
            handlerID = 0
        }
        if let retained = retainedBox {
            retained.release()
            retainedBox = nil
        }
    }

    deinit {
        if handlerID != 0 {
            strata_adw_style_manager_disconnect(gulong(handlerID))
            handlerID = 0
        }
        if let retained = retainedBox {
            retained.release()
            retainedBox = nil
        }
    }

    /// Forces libadwaita color scheme (`-1` light, `1` dark, `0` system default) for live tests.
    public static func setAdwaitaColorSchemeOverride(_ mode: Int32) {
        strata_adw_style_manager_set_color_scheme(mode)
    }
}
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

        var retainedReconciler: Reconciler?
        var retainedBackend: GTK4AdwaitaBackend?
        var retainedThemeObserver: GTK4ColorSchemeObserver?

        let box = GTKActivationBox {
            let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
            var initialEnv = EnvironmentValues()
            initialEnv.colorScheme = strata_adw_style_manager_get_dark() != 0 ? .dark : .light
            let reconciler = Reconciler(backend: backend, environment: initialEnv)
            let window = strata_adw_window_new(app, self.title, Int32(self.defaultWidth), Int32(self.defaultHeight))

            backend.onRootChanged = { rootPtr in
                strata_adw_window_set_content(window, rootPtr)
            }

            reconciler.mount(rootView())
            let themeObserver = GTK4ColorSchemeObserver(reconciler: reconciler)
            strata_window_present(window)

            retainedBackend = backend
            retainedReconciler = reconciler
            retainedThemeObserver = themeObserver
            _ = (retainedBackend, retainedReconciler, retainedThemeObserver)
        }

        let rawBox = Unmanaged.passRetained(box).toOpaque()
        _ = strata_adw_app_connect_activate(app, { raw in
            guard let raw else { return }
            let box = Unmanaged<GTKActivationBox>.fromOpaque(raw).takeUnretainedValue()
            MainActor.assumeIsolated {
                box.activate()
            }
        }, rawBox)

        let exitCode = strata_adw_app_run(app)
        retainedThemeObserver?.stop()
        Unmanaged<GTKActivationBox>.fromOpaque(rawBox).release()
        return exitCode
    }
    #endif
}
