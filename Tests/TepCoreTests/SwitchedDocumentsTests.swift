import Foundation
import Observation
import Testing
@testable import TepCore

@Observable @MainActor final class SwitchedDocument: Identifiable { let id: Int; var points: Int; var name: String; init(_ id: Int, _ p: Int) { self.id = id; points = p; name = "doc\(id)" } }
@MainActor final class SwitchingStore { var docs: [SwitchedDocument] = []; var set: ((_ docs: [SwitchedDocument]?, _ id: Int?, _ busy: Bool?) -> Void)? }
struct SwitchedScene { let doc: SwitchedDocument; let scale: Double; var onEdit: () -> Void = {} }
struct SwitchedOverlay: ViewModifier { let scene: SwitchedScene; @Environment(\.isEnabled) var on
    func body(content: Content) -> some View { content.overlay { Text(verbatim: "mod \(scene.doc.name) \(on)") } } }
struct SwitchedCaption: ViewModifier { let scene: SwitchedScene; func body(content: Content) -> some View { VStack { content; Text(verbatim: "plain \(scene.doc.id)") } } }
struct SwitchedStack: ViewModifier { func body(content: Content) -> some View { VStack { content } } }
struct SwitchedWrapper<C: View>: View { let content: C; var body: some View { HStack { content } } }
struct SwitchedRow: ViewModifier { func body(content: Content) -> some View { SwitchedWrapper(content: content) } }
struct SwitchedDrawing: View { let scene: SwitchedScene; var body: some View {
    Canvas { c, _ in c.fill(Path(CGRect(x: 0, y: 0, width: Double(scene.doc.points), height: 1)), with: .color(.red)) }.frame(width: 50, height: 50)
        .accessibilityChildren { ForEach(0..<scene.doc.points, id: \.self) { Text(verbatim: "p\($0)") } } } }
struct SwitchedLabel: View { let scene: SwitchedScene; var body: some View { Text(verbatim: "\(scene.doc.name) \(scene.doc.points)") } }
struct SwitchedState: View { let doc: SwitchedDocument; @Environment(\.isEnabled) var on; var body: some View { Text(verbatim: "\(doc.name) \(on)") } }
struct SwitchedPage: View { let doc: SwitchedDocument; @State private var zoom = 1.0
    var body: some View {
        let scene = SwitchedScene(doc: doc, scale: zoom)
        ZStack { SwitchedDrawing(scene: scene); SwitchedLabel(scene: scene).modifier(SwitchedRow()); SwitchedState(doc: doc).modifier(SwitchedStack()); GeometryReader { _ in SwitchedDrawing(scene: scene) } }
            .modifier(SwitchedOverlay(scene: scene)).modifier(SwitchedCaption(scene: scene)).background { SwitchedDrawing(scene: scene) }
    } }
struct SwitchedTabs: View { let docs: [SwitchedDocument]; @Binding var id: Int; var body: some View { HStack { ForEach(docs) { d in Button(d.name) { id = d.id } } } } }
struct SwitchedRoot: View { let store: SwitchingStore; @State var docs: [SwitchedDocument]; @State var id: Int; @State var busy: Bool
    var current: SwitchedDocument { docs.first { $0.id == id } ?? docs[0] }
    var body: some View {
        VStack { SwitchedTabs(docs: docs, id: $id); SwitchedPage(doc: current).disabled(busy); SwitchedWrapper(content: SwitchedPage(doc: current)) }
            .onAppear { store.set = { d, i, b in if let d { docs = d }; if let i { id = i }; if let b { busy = b } } }
    } }

/// The same numbers in each run.
struct FixedNumbers: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Views that keep their bodies must show what a page that is made anew does.
@Suite("After changes, a page is the same as a new one")
@MainActor
struct SwitchedDocumentsTests {
    private func shown(_ backend: MockBackend) -> [String] {
        func walk(_ handle: WidgetHandle) -> [String] {
            guard let widget = backend.widgets[handle] else { return ["none"] }
            let look = widget.descriptor.properties
            let commands = look.canvasCommands.map { String(describing: $0) } ?? ""
            return ["\(widget.descriptor.kind) \(look.text ?? "") \(look.title ?? "") \(look.isDisabled.map(String.init) ?? "-") \(commands)"]
                + widget.children.flatMap(walk)
        }
        return backend.rootHandle.map(walk) ?? []
    }

    @Test("Documents that are loaded, chosen and edited, while the environment changes")
    func switches() async {
        var rng = FixedNumbers(state: 7)
        for auto in [true, false] { for run in 0..<20 {
            var docs = [SwitchedDocument(0, 0)], id = 0, busy = true, log: [String] = []
            let store = SwitchingStore(), backend = MockBackend(autoFlush: auto), r = Reconciler(backend: backend)
            r.mount(SwitchedRoot(store: store, docs: docs, id: id, busy: busy)); r.flushIfNeeded()
            for step in 0..<6 {
                switch run < 4 && step == 0 ? 0 : Int.random(in: 0..<6, using: &rng) {
                case 0: docs.append(SwitchedDocument(docs.count, docs.count + 2)); id = docs.count - 1; busy = false; store.set?(docs, nil, nil); if run % 2 == 0 { r.flushIfNeeded() }; store.set?(nil, id, nil); store.set?(nil, nil, busy); log.append("load")
                case 1: busy.toggle(); store.set?(nil, nil, busy); log.append("busy")
                case 2: id = Int.random(in: 0..<docs.count, using: &rng); store.set?(nil, id, nil); log.append("id \(id)")
                case 3: docs[id].points += 1; log.append("points")
                case 4: busy.toggle(); id = Int.random(in: 0..<docs.count, using: &rng); store.set?(nil, id, busy); log.append("both \(id)")
                default: docs[id].name += "x"; busy.toggle(); store.set?(nil, nil, busy); log.append("name+busy")
                }
                r.flushIfNeeded()
                let fresh = MockBackend(autoFlush: true), r2 = Reconciler(backend: fresh)
                r2.mount(SwitchedRoot(store: SwitchingStore(), docs: docs, id: id, busy: busy)); r2.flushIfNeeded()
                let a = shown(backend), b = shown(fresh)
                let different = zip(a, b).filter { $0 != $1 }.prefix(3).map { "\($0.0) instead of \($0.1)" }
                #expect(a == b, "\(log): \(different)")
                r2.unmount()
            }
            r.unmount()
            await Task.yield() // to the tests that wait for a clock
        } }
    }
}
