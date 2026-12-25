#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

extension GTK4LiveBackendTests {
    @MainActor
    private func show(_ view: some View, _ body: (GTK4AdwaitaBackend, Reconciler) async throws -> Void) async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        defer { reconciler.unmount() }
        var thrown: (any Error)?
        await backend.withLiveTestWindow(width: 400, height: 400) {
            for _ in 0..<12 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            do { try await body(backend, reconciler) } catch { thrown = error }
        }
        if let thrown { throw thrown }
    }

    @Test("Pages of a navigation have the room of the window, also with a toolbar, a search field or a grid")
    func livePagesFill() async throws {
        let red = Color(red: 1, green: 0, blue: 0)
        let pages: [(name: String, page: AnyView, isTall: Bool)] = [
            ("toolbar", AnyView(ScrollView { Text("a").named("in") }.navigationTitle("T").toolbar { Button("A") {} }), false),
            ("search", AnyView(List { Text("a").named("in") }.searchable(text: .constant("")).navigationTitle("T")), false),
            ("canvas", AnyView(Canvas { context, size in context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(red)) }.named("in")), true),
            ("grid", AnyView(LazyVGrid(columns: [GridItem(), GridItem()], spacing: 0) { red.frame(height: 40).named("in"); red.frame(height: 40) }), false),
        ]
        for (name, page, isTall) in pages {
            try await show(NavigationStack { page }) { backend, _ in
                let handle = try #require(backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == "in" }?.key)
                let size = backend.liveSize(of: handle)
                #expect(size.width > (name == "grid" ? 150 : 5) && size.height > (isTall ? 300 : 10), "\(name): \(size)")
            }
        }
        // The focus is in the list then, but nothing is chosen.
        struct Plants: View {
            @State var plant: Int?
            var body: some View { List(selection: $plant) { Text("a").tag(1); Text("plant \(plant ?? 0)").tag(2) } }
        }
        try await show(Plants()) { backend, _ in
            #expect(backend.liveWidgets.values.contains { $0.properties.text == "plant 0" })
            let list = try #require(backend.liveWidgets.first { $0.value.kind == .list }?.key)
            #expect(backend.liveSelectedRow(of: list) == nil)
            backend.emitNativeListSelect(for: list, index: 0)
            #expect(backend.liveSelectedRow(of: list) == 0)
        }
    }

    @Test("A custom layout shows each of the views that an app's own view is made of")
    func liveSeveralViewsInALayout() async throws {
        struct Row: Layout {
            func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
                CGSize(width: CGFloat(subviews.count) * 60, height: 40)
            }
            func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
                for (index, subview) in subviews.enumerated() {
                    subview.place(at: CGPoint(x: bounds.minX + CGFloat(index) * 60, y: bounds.minY), proposal: ProposedViewSize(width: 40, height: 40))
                }
            }
        }
        struct Beds: View {
            var body: some View {
                Color(red: 1, green: 0, blue: 0).frame(width: 40, height: 40).named("first")
                Color(red: 0, green: 1, blue: 0).frame(width: 40, height: 40).named("second")
            }
        }
        try await show(Row { Beds() }) { backend, _ in
            for (name, color) in [("first", 0xFF0000), ("second", 0x00FF00)] {
                let handle = try #require(backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == name }?.key)
                #expect(backend.liveColor(of: handle, x: 20, y: 20) == color, "\(name)")
            }
        }
    }
}

private extension View {
    func named(_ name: String) -> some View { VStack(spacing: 0) { self }.accessibilityIdentifier(name) }
}
#endif
