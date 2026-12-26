import SwiftUI
import UniformTypeIdentifiers

/// As an app with a delegate has it. build.sh starts from this instead of ContentView.
@MainActor private var delegateCalls = ""

private class AppDelegate: NSObject, UIApplicationDelegate {
    private let name = "delegate"
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        delegateCalls = "\(name) launched"
        return true
    }
    func applicationDidBecomeActive(_ application: UIApplication) {
        if !delegateCalls.hasSuffix("active") { delegateCalls += " active" }
    }
}

public struct DelegateApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var seeds = 0
    public init() {}
    public var body: some Scene {
        WindowGroup { Root() }
        WindowGroup(id: "plot", for: Int.self) { $number in PlotWindow(number: number ?? 0, seeds: $seeds) }
    }
}

/// The main page, until a link asks for one of Screens.swift.
private struct Root: View {
    @State private var screen: String?
    var body: some View {
        Group {
            if let screen { Screens(name: screen).id(screen) } else { ContentView() }
        }
        .onOpenURL { if $0.host == "screen" { screen = $0.lastPathComponent } }
    }
}

/// What device_test.py drives. Each `Text` that it reads is "name value".
public struct ContentView: View {
    @State private var taps = 0
    @State private var name = ""
    @FocusState private var isNaming: Bool
    @State private var task = "waiting"
    @State private var showsSheet = false
    @State private var isOn = false
    @State private var exports = false
    @State private var imports = false
    @State private var file = "none"
    @State private var pasted = "nothing"
    @State private var links = ""
    @SceneStorage("scene") private var scene = 0
    @AppStorage("setting") private var setting = 0
    @AppStorage("group", store: UserDefaults(suiteName: "group.device.test")) private var group = 0
    @AppStorage("phases") private var phases = ""
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var phase

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    Text(verbatim: "taps \(taps)")
                    Text(verbatim: "links\(links)")
                    Text(verbatim: "saved \(scene) \(setting) \(group) \(UserDefaults.standard.integer(forKey: "direct")) \(UserDefaults(suiteName: "other.device.test")?.integer(forKey: "direct") ?? -1)")
                    Text(verbatim: "scheme \(scheme == .dark ? "dark" : "light")")
                    Text(verbatim: "task \(task)")
                    Text(verbatim: "phases\(phases)")
                    Text(verbatim: "switch \(isOn)")
                    Button("Tap") {
                        taps += 1
                        scene += 1
                        setting += 1
                        group += 1
                        UserDefaults.standard.set(setting, forKey: "direct")
                        UserDefaults(suiteName: "other.device.test")?.set(setting, forKey: "direct")
                        phases = ""
                    }
                    Toggle("Switch", isOn: $isOn)
                    Text(verbatim: "hello \(name)")
                    TextField("Name", text: $name).focused($isNaming).onSubmit { isNaming = false }
                    Text(verbatim: "pasted \(pasted)")
                    PasteButton(payloadType: String.self) { pasted = $0.joined() }
                    Text(verbatim: "file \(file)")
                    Button("Export") { exports = true }
                    Button("Import") { imports = true }
                    Button("Sheet") { showsSheet = true }
                    NavigationLink("Next") { List(0..<200) { Text(verbatim: "row \($0)") } }
                }
                .padding()
            }
            .navigationTitle("Device test")
        }
        .fileExporter(isPresented: $exports, document: Note(text: "from the app"), contentType: .plainText,
                      defaultFilename: "tepui-device-test.txt") { result in
            file = (try? result.get()) == nil ? "not saved" : "saved"
        }
        .fileImporter(isPresented: $imports, allowedContentTypes: [.plainText]) { result in
            file = (try? String(contentsOf: result.get(), encoding: .utf8)) ?? "not read"
        }
        .sheet(isPresented: $showsSheet) {
            VStack {
                Text(verbatim: "in the sheet")
                Text(verbatim: delegateCalls)
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(200))
            task = await Task.detached { "done" }.value
        }
        .onOpenURL { links += " \($0.absoluteString)" }
        .onChange(of: phase) { _, new in phases += " \(new)" }
    }
}

struct Note: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    var text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
