import Foundation
import Testing
@testable import TepCore

extension FocusedValues {
    fileprivate var bed: Binding<String>? {
        get { self[BedKey.self] }
        set { self[BedKey.self] = newValue }
    }
    fileprivate var chosen: Binding<Set<Int>>? {
        get { self[ChosenKey.self] }
        set { self[ChosenKey.self] = newValue }
    }
    private struct BedKey: FocusedValueKey { typealias Value = Binding<String> }
    private struct ChosenKey: FocusedValueKey { typealias Value = Binding<Set<Int>> }
}

@Suite("Values that one view offers to commands", .serialized)
@MainActor
struct FocusedValuesTogetherTests {
    /// What the menu's button saw: never one value of the view without the other.
    @MainActor private final class Seen { static var all: [String] = [] }

    private struct WaterButton: View {
        @Binding var bed: String?
        @Binding var chosen: Set<Int>?
        var body: some View {
            let _ = Seen.all.append("\(bed ?? "-") \(chosen.map { "\($0.count)" } ?? "-")")
            Button("Water") { bed = "wet" }.disabled(bed == nil || chosen?.isEmpty != false)
        }
    }

    private struct PlantCommands: Commands {
        @FocusedBinding(\.bed) private var bed: String?
        @FocusedBinding(\.chosen) private var chosen: Set<Int>?
        var body: some Commands { CommandMenu("Plants") { WaterButton(bed: $bed, chosen: $chosen) } }
    }

    private struct Detail: View {
        @State var bed = "dry"
        @State var chosen: Set<Int> = []
        var body: some View {
            VStack { Text(bed); Button("Choose") { chosen = [1] } }
                .focusedSceneValue(\.bed, $bed)
                .focusedSceneValue(\.chosen, $chosen)
        }
    }

    private struct Page: View {
        @State var shows = false
        var body: some View {
            Button("Show") { shows.toggle() }
            if shows { Detail() }
        }
    }

    private struct Garden: App {
        var body: some Scene { WindowGroup { Page() }.commands { PlantCommands() } }
    }

    @Test("Commands see both values of a view, or none, and follow them")
    func together() throws {
        Seen.all = []
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(AppSceneView(Garden()))
        func tap(_ title: String) throws {
            backend.tap(try #require(backend.findWidgets { $0.descriptor.kind == .button && $0.descriptor.properties.title == title }.first).handle)
            reconciler.flushIfNeeded()
        }
        try tap("Show")
        #expect(Seen.all.last == "dry 0")
        try tap("Choose")
        #expect(Seen.all.last == "dry 1")
        try tap("Show")
        #expect(Seen.all.last == "- -")
        try tap("Show")
        let count = Seen.all.count
        reconciler.unmount()
        #expect(Seen.all.count == count, "Nothing is drawn while the app closes")
        #expect(Seen.all.allSatisfy { !$0.contains("-") || $0 == "- -" }, "\(Seen.all)")
    }
}
