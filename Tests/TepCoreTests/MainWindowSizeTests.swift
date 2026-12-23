import Foundation
import TepCLICore
@testable import TepGTK
import Testing
@testable import TepCore

private struct SizedApp: App {
    var body: some Scene {
        Window("Help", id: "help") { Text("Help") }.defaultSize(width: 300, height: 200)
        WindowGroup { Text("Main") }.defaultSize(width: 1000, height: 700).environment(\.colorScheme, .dark)
        Settings { Text("Settings") }.defaultSize(width: 400, height: 300)
    }
}

private struct FittingApp: App {
    var body: some Scene {
        WindowGroup { Text("Main") }.windowResizability(.contentSize).defaultSize(width: 500, height: 400)
    }
}

private struct PlainApp: App {
    var body: some Scene { WindowGroup { Text("Main") } }
}

@Suite("Main window size") @MainActor
struct MainWindowSizeTests {
    @Test("The main window's size is its scene's, not another window's")
    func size() {
        #expect(TepAppLauncher.primaryWindowSize(of: SizedApp()) == CGSize(width: 1000, height: 700))
        #expect(TepAppLauncher.primaryWindowSize(of: PlainApp()) == nil)
        #expect(TepAppLauncher.primaryWindowSize(of: FittingApp()) == CGSize(width: 500, height: 400))
    }

    @Test("A window is told to fit its content before that is shown")
    func fitting() {
        let window = TepHostWindow(setTitle: { _ in }, present: {})
        defer { window.didClose() }
        var fits: [Bool] = []
        window.setFitsContent = { fits.append($0) }
        var environment = EnvironmentValues()
        environment.hostWindow = window
        let reconciler = Reconciler(backend: MockBackend(autoFlush: true), environment: environment)
        reconciler.mount(AppSceneView(FittingApp()))
        #expect(fits.contains(true) && !fits.contains(false))
    }

    #if os(Linux)
    @Test("Text has one size, a list and colors stretch")
    func stretching() {
        func stretches(_ view: some View) -> Bool {
            let backend = GTK4AdwaitaBackend(enableLiveDisplay: false)
            let reconciler = Reconciler(backend: backend)
            defer { reconciler.unmount() }
            reconciler.mount(view)
            return backend.contentStretches
        }
        #expect(!stretches(VStack { Text("a"); Button("b") {} }))
        #expect(!stretches(Color.red.frame(width: 20, height: 20)))
        #expect(stretches(VStack { Text("a"); Color.red }))
        #expect(stretches(List { Text("a") }))
    }
    #endif
}

@Suite("What the Linux desktop knows an app by") @MainActor
struct ApplicationIDTests {
    @Test("Every app has an ID of its own")
    func fromExecutable() {
        func id(_ executable: String, _ environment: [String: String] = [:], bundle: String? = nil) -> String {
            GTK4AppHost.defaultApplicationID(environment: environment, bundleID: bundle, executable: executable)
        }
        #expect(id("/usr/bin/TrailLog") == "dev.tepui.TrailLog")
        #expect(id("2 Do-it") == "dev.tepui._2_Do_it")
        #expect(id("") == "dev.tepui._")
        #expect(id("App", bundle: "org.a.App") == "org.a.App")
        #expect(id("App", ["FLATPAK_ID": "org.b.App"], bundle: "org.a.App") == "org.b.App")
        #expect(id("App", ["TEPUI_APP_ID": "org.c.App", "FLATPAK_ID": "org.b.App"]) == "org.c.App")
    }

    @Test("Packages give the app the ID its desktop entry has")
    func packages() throws {
        func files(_ format: TepPackageFormat, _ bundleID: String?) throws -> [TepPackageFileWrite] {
            var options = TepPackageOptions(
                targetOS: .linux, arch: .x86_64, format: format, product: "App", appName: "My App", outputDir: "/tmp/dist")
            if let bundleID { options.bundleID = bundleID }
            return try TepPackagePlanner.plan(options: options, host: TepHostPlatform(os: .linux, arch: .x86_64)).generatedFiles
        }
        for (bundleID, id) in [(nil, "dev.tepui.app.my_app"), ("org.a.App", "org.a.App")] {
            let deb = try files(.deb, bundleID)
            #expect(deb.contains { $0.path.hasSuffix("/applications/\(id).desktop") && $0.contents.contains("StartupWMClass=\(id)\n") })
            #expect(deb.contains { $0.path.hasSuffix("/usr/bin/my-app") && $0.contents.contains("TEPUI_APP_ID=\"\(id)\"") })
            #expect(try files(.appimage, bundleID).contains { $0.path.hasSuffix("/AppRun") && $0.contents.contains("TEPUI_APP_ID=\"\(id)\"") })
            #expect(try files(.flatpak, bundleID).contains { $0.path.hasSuffix("/\(id).flatpak.yml") })
        }
    }

    @Test("Styles of one window do not name another's widgets")
    func styles() {
        let handle = WidgetHandle(rawValue: 7)
        #expect(GTK4StyleRenderer.cssClass(for: handle) == "tepui-w-7")
        #expect(GTK4StyleRenderer.cssClass(for: handle, inWindow: 2) == "tepui-w2-7")
        var properties = WidgetProperties()
        properties.cornerRadius = 5
        #expect(GTK4StyleRenderer.cssRules(for: properties, handle: handle, inWindow: 2).hasPrefix(".tepui-w2-7 {"))
    }
}
