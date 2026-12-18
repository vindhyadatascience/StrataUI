import Testing
@testable import StrataCore

@Suite("Reconciler & Structural Identity")
@MainActor
struct ReconcilerTests {

    @Test("Minimal imperative patching: unchanged widgets are not updated")
    func minimalPatching() {
        struct HeaderAndValue: View {
            let value: Int
            var body: some View {
                VStack(spacing: 8) {
                    Text("Static Header")
                    Text("Value: \(value)")
                }
            }
        }

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(HeaderAndValue(value: 1))
        let initialHeader = backend.findWidgets { $0.descriptor.properties.text == "Static Header" }.first!
        let initialValue = backend.findWidgets { $0.descriptor.properties.text == "Value: 1" }.first!
        #expect(backend.stats.createCount == 3) // VStack + 2 Texts

        backend.resetStats()
        reconciler.update(HeaderAndValue(value: 2))

        // No widgets created or destroyed; only the dynamic Text was updated!
        #expect(backend.stats.createCount == 0)
        #expect(backend.stats.destroyCount == 0)
        #expect(backend.stats.updateCount == 1)
        #expect(backend.widgets[initialHeader.handle]?.descriptor.properties.text == "Static Header")
        #expect(backend.widgets[initialValue.handle]?.descriptor.properties.text == "Value: 2")
    }

    @Test("Conditional branch flip destroys old widget and resets @State")
    func conditionalBranchResetsState() {
        struct BranchLeaf: View {
            @State private var clicks = 0
            let label: String
            var body: some View {
                Button("\(label):\(clicks)") {
                    clicks += 1
                }
            }
        }

        struct ToggleBranchView: View {
            let showFirst: Bool
            var body: some View {
                if showFirst {
                    BranchLeaf(label: "A")
                } else {
                    BranchLeaf(label: "B")
                }
            }
        }

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(ToggleBranchView(showFirst: true))
        let buttonA = backend.findFirst(kind: .button)!
        #expect(buttonA.descriptor.properties.title == "A:0")

        backend.tap(buttonA.handle)
        #expect(backend.widgets[buttonA.handle]?.descriptor.properties.title == "A:1")

        // Flip to branch B -> destroys A, mounts B
        reconciler.update(ToggleBranchView(showFirst: false))
        #expect(backend.widgets[buttonA.handle] == nil)
        let buttonB = backend.findFirst(kind: .button)!
        #expect(buttonB.handle != buttonA.handle)
        #expect(buttonB.descriptor.properties.title == "B:0")

        // Flip back to branch A -> fresh state (clicks == 0)
        reconciler.update(ToggleBranchView(showFirst: true))
        let freshA = backend.findFirst(kind: .button)!
        #expect(freshA.descriptor.properties.title == "A:0")
    }

    @Test("Explicit .id() resets state and replaces native widget when ID changes")
    func explicitIDResetsSubtree() {
        struct CounterLeaf: View {
            @State private var count = 0
            var body: some View {
                Button("Count \(count)") { count += 1 }
            }
        }

        struct Container: View {
            let resetToken: Int
            var body: some View {
                CounterLeaf().id(resetToken)
            }
        }

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(Container(resetToken: 1))
        let firstHandle = backend.findFirst(kind: .button)!.handle
        backend.tap(firstHandle)
        #expect(backend.widgets[firstHandle]?.descriptor.properties.title == "Count 1")

        reconciler.update(Container(resetToken: 2))
        let secondHandle = backend.findFirst(kind: .button)!.handle
        #expect(secondHandle != firstHandle)
        #expect(backend.widgets[secondHandle]?.descriptor.properties.title == "Count 0")
    }

    @Test("ForEach preserves widget handles and @State across reorders and insertions")
    func forEachKeyedIdentityPreservation() {
        struct RowItem: Identifiable {
            let id: String
            let title: String
        }

        struct StatefulRow: View {
            let title: String
            @State private var taps = 0
            var body: some View {
                Button("\(title)-\(taps)") { taps += 1 }
            }
        }

        struct RowList: View {
            let items: [RowItem]
            var body: some View {
                VStack {
                    ForEach(items) { item in
                        StatefulRow(title: item.title)
                    }
                }
            }
        }

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(RowList(items: [
            RowItem(id: "a", title: "Alpha"),
            RowItem(id: "b", title: "Beta"),
        ]))

        let alphaHandle = backend.findWidgets { $0.descriptor.properties.title == "Alpha-0" }.first!.handle
        let betaHandle = backend.findWidgets { $0.descriptor.properties.title == "Beta-0" }.first!.handle

        // Increment Alpha's private @State
        backend.tap(alphaHandle)
        #expect(backend.widgets[alphaHandle]?.descriptor.properties.title == "Alpha-1")

        backend.resetStats()

        // Reorder and insert Gamma at the front
        reconciler.update(RowList(items: [
            RowItem(id: "c", title: "Gamma"),
            RowItem(id: "b", title: "Beta"),
            RowItem(id: "a", title: "Alpha"),
        ]))

        // Only Gamma was created; Alpha and Beta kept their exact handles and Alpha kept taps == 1!
        #expect(backend.stats.createCount == 1)
        #expect(backend.stats.destroyCount == 0)
        #expect(backend.widgets[alphaHandle]?.descriptor.properties.title == "Alpha-1")
        #expect(backend.widgets[betaHandle]?.descriptor.properties.title == "Beta-0")

        let stack = backend.findFirst(kind: .vStack)!
        #expect(stack.children.count == 3)
        #expect(stack.children[1] == betaHandle)
        #expect(stack.children[2] == alphaHandle)
    }

    @Test("Lifecycle hooks: .onAppear fires once and .onChange fires on value changes")
    func lifecycleModifiers() {
        var appearCount = 0
        var changes: [(Int, Int)] = []

        struct LifecycleView: View {
            let value: Int
            let onAppearAction: @MainActor () -> Void
            let onChangeAction: @MainActor (Int, Int) -> Void

            var body: some View {
                Text("v=\(value)")
                    .onAppear(perform: onAppearAction)
                    .onChange(of: value, onChangeAction)
            }
        }

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(LifecycleView(
            value: 10,
            onAppearAction: { appearCount += 1 },
            onChangeAction: { old, new in changes.append((old, new)) }
        ))
        #expect(appearCount == 1)
        #expect(changes.isEmpty)

        // Same value -> no onAppear, no onChange
        reconciler.update(LifecycleView(
            value: 10,
            onAppearAction: { appearCount += 1 },
            onChangeAction: { old, new in changes.append((old, new)) }
        ))
        #expect(appearCount == 1)
        #expect(changes.isEmpty)

        // New value -> onChange fires with (10, 20), onAppear still 1
        reconciler.update(LifecycleView(
            value: 20,
            onAppearAction: { appearCount += 1 },
            onChangeAction: { old, new in changes.append((old, new)) }
        ))
        #expect(appearCount == 1)
        #expect(changes.count == 1)
        #expect(changes[0].0 == 10)
        #expect(changes[0].1 == 20)
    }
}
