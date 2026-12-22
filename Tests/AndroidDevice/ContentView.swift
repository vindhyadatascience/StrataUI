import SwiftUI

/// What device_test.py drives. Each `Text` that it reads is "name value".
public struct ContentView: View {
    @State private var taps = 0
    @State private var name = ""
    @State private var task = "waiting"
    @State private var showsSheet = false
    @State private var isOn = false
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
                    Text(verbatim: "saved \(scene) \(setting) \(group) \(UserDefaults.standard.integer(forKey: "direct"))")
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
                        phases = ""
                    }
                    Toggle("Switch", isOn: $isOn)
                    Text(verbatim: "hello \(name)")
                    TextField("Name", text: $name)
                    Button("Sheet") { showsSheet = true }
                    NavigationLink("Next") { List(0..<200) { Text(verbatim: "row \($0)") } }
                }
                .padding()
            }
            .navigationTitle("Device test")
        }
        .sheet(isPresented: $showsSheet) { Text(verbatim: "in the sheet") }
        .task {
            try? await Task.sleep(for: .milliseconds(200))
            task = await Task.detached { "done" }.value
        }
        .onChange(of: phase) { _, new in phases += " \(new)" }
    }
}
