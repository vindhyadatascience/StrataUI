import Foundation
import SwiftUI

/// Unmodified, 100% vanilla `import SwiftUI` screen with ZERO TepUI imports and ZERO `#if` guards.
///
/// - On macOS/iOS: compiles directly against Apple's real `SwiftUI` framework.
/// - On Linux: compiles against `TepUI` (`TepCore` + live `TepGTK` GTK4/libadwaita).
/// - On Windows: compiles against `TepUI` (`TepCore` + `TepWinUI` WinUI 3).
/// - On Android: compiles against `TepUI` (`TepCore` + `TepAndroid` Compose Material 3).
@MainActor
public struct DropInSampleView: View {
    private enum FocusField: Hashable {
        case username
        case apiKey
    }

    private struct MetricRow: Identifiable {
        let id: String
        let name: String
        let status: String
    }

    @AppStorage("strata.sample.theme") private var savedTheme = "system"
    @SceneStorage("strata.sample.draft") private var draftFilter = ""
    @FocusState private var focusedField: FocusField?
    @State private var navPath = NavigationPath()
    @State private var selectedEnv = "dev"
    @State private var username = "ada"
    @State private var password = ""
    @State private var notes = "Shared SwiftUI notes"
    @State private var searchText = ""
    @State private var threshold: Double = 0.5
    @State private var replicas: Int = 2
    @State private var scheduledDate = Date(timeIntervalSince1970: 1_700_000_000)
    @State private var accentChoice = Color.blue
    @State private var notificationsEnabled = true
    @State private var advancedExpanded = true
    @State private var showSheet = false
    @State private var showPopover = false
    @State private var showInspector = false
    @State private var showAlert = false
    @State private var showConfirm = false
    @State private var loadedCount = 0

    public init() {}

    public var body: some View {
        NavigationSplitView {
            List {
                Section("Workspace") {
                    NavigationLink("Overview") {
                        Text("Overview Detail")
                    }
                    Label("Metrics", systemImage: "chart.bar")
                        .badge(replicas)
                }
            }
            .listStyle(.sidebar)
            .searchable(text: $searchText, prompt: "Filter items")
        } detail: {
            NavigationStack(path: $navPath) {
                Form {
                    Section("Account") {
                        TextField("Username", text: $username)
                            .textFieldStyle(.roundedBorder)
                            .focused($focusedField, equals: .username)
                            .onSubmit {
                                loadedCount += 1
                            }
                        SecureField("API Key", text: $password)
                            .focused($focusedField, equals: .apiKey)
                        Toggle("Notifications", isOn: $notificationsEnabled)
                        Picker("Environment", selection: $selectedEnv) {
                            Text("Dev").tag("dev")
                            Text("Staging").tag("staging")
                            Text("Prod").tag("prod")
                        }
                        .pickerStyle(.segmented)
                        Text("Theme: \(savedTheme)")
                    }

                    Section("Parameters") {
                        Slider(value: $threshold, in: 0...1, step: 0.1)
                        ProgressView("Completion", value: threshold, total: 1.0)
                        Stepper("Replicas: \(replicas)", value: $replicas, in: 1...10)
                        DatePicker("Schedule", selection: $scheduledDate, displayedComponents: [.date])
                        ColorPicker("Accent", selection: $accentChoice)
                        DisclosureGroup("Advanced", isExpanded: $advancedExpanded) {
                            GroupBox("Notes") {
                                TextEditor(text: $notes)
                                    .frame(height: 80)
                            }
                        }
                    }

                    Section("Preview") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Loaded \(loadedCount) records")
                                .font(.headline)
                                .bold()
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)

                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(.blue)
                                    .frame(width: 24, height: 24)
                                Circle()
                                    .stroke(.green, lineWidth: 2)
                                    .frame(width: 16, height: 16)
                                LinearGradient(colors: [.blue, .purple], startPoint: .leading, endPoint: .trailing)
                                    .frame(width: 40, height: 16)
                                    .cornerRadius(4)
                                Gauge(value: threshold, in: 0...1) {
                                    Text("Load")
                                }
                                AsyncImage(url: nil) { image in
                                    image.resizable().aspectRatio(contentMode: .fit)
                                } placeholder: {
                                    ProgressView()
                                }
                                .frame(width: 24, height: 24)
                                Spacer()
                                ShareLink("Share", item: URL(string: "https://github.com/vindhyadatascience/TepUI")!)
                                Link("Docs", destination: URL(string: "https://github.com/vindhyadatascience/TepUI")!)
                            }
                            .accessibilityHint("Preview status strip")
                            .accessibilityIdentifier("preview.status.strip")

                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                                Text("Status")
                                Text(notificationsEnabled ? "Active" : "Muted")
                            }
                            .contextMenu {
                                Button("Toggle Notifications") {
                                    notificationsEnabled.toggle()
                                }
                            }

                            Table([
                                MetricRow(id: "1", name: "Build", status: "Pass"),
                                MetricRow(id: "2", name: "Tests", status: "Pass"),
                            ]) {
                                TableColumn("Check", value: \.name)
                                TableColumn("Result", value: \.status)
                            }

                            Button(action: { showSheet = true }) {
                                Label("Inspect", systemImage: "info.circle")
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.blue)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .shadow(radius: 2)

                            Button("Reset", role: .destructive) {
                                showAlert = true
                            }
                            .buttonStyle(.bordered)

                            NavigationLink("Open Build Report", value: selectedEnv)
                        }
                        .overlay(alignment: .topTrailing) {
                            EmptyView()
                        }
                        .background {
                            RoundedRectangle(cornerRadius: 8).fill(.clear)
                        }
                    }
                }
                .navigationTitle("Drop-In SwiftUI")
                .inspector(isPresented: $showInspector) {
                    Text("Inspector Panel")
                }
                .navigationDestination(for: String.self) { envName in
                    Text("Report for \(envName)")
                }
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Menu("Actions", systemImage: "plus") {
                            Button("Refresh") { loadedCount += 1 }
                        }
                    }
                }
                .sheet(isPresented: $showSheet) {
                    ContentUnavailableView(
                        "No Extra Details",
                        systemImage: "doc",
                        description: Text("Rendered from unmodified SwiftUI source.")
                    )
                }
                .alert("Reset settings?", isPresented: $showAlert) {
                    Button("Cancel", role: .cancel) {}
                    Button("Reset", role: .destructive) {
                        replicas = 2
                    }
                }
                .popover(isPresented: $showPopover) {
                    Text("Popover Info")
                }
                .confirmationDialog("Export Options", isPresented: $showConfirm) {
                    Button("Export JSON") { loadedCount += 1 }
                    Button("Cancel", role: .cancel) {}
                }
                .task {
                    loadedCount = 1
                }
                .onDisappear {
                    draftFilter = searchText
                }
            }
        }
    }
}

#Preview {
    DropInSampleView()
}

#Preview("Landscape", traits: .landscapeLeft, .sizeThatFitsLayout) {
    @Previewable @State var count = 3
    Text("Count: \(count)")
    Button("Add") { count += 1 }
}
