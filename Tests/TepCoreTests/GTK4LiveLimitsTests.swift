#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

@MainActor private var seen: [String: CGRect] = [:]

private extension View {
    func tell(_ name: String) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { seen[name] = $0 }
    }
}

private struct Wide: View { var body: some View { Color.red.frame(maxWidth: .infinity, minHeight: 10, maxHeight: 10) } }
private struct Grow: View { @State var wide = false; var body: some View { ScrollView { VStack(spacing: 0) { if wide { Wide().tell("wide") } else { Text("body").tell("text") } }.tell("stack") }.task { try? await Task.sleep(for: .milliseconds(150)); wide = true } } }
/// Where the views are on macOS, across a window of 900 points: left edge, width and sometimes height.
@MainActor private let limitCases: [(name: String, expected: String, view: AnyView)] = [
    ("scroll text", "text: middle", AnyView(ScrollView { Text("body").tell("text") })),
    ("scroll stack", "stack: middle", AnyView(ScrollView { VStack(alignment: .leading) { Text("body").tell("a"); Text("longer body").tell("b") }.tell("stack") })),
    ("scroll lazy", "lazy: 0 900", AnyView(ScrollView { LazyVStack(alignment: .leading) { Text("body").tell("a") }.tell("lazy") })),
    ("scroll hstack", "h: 0 900", AnyView(ScrollView { HStack { Text("body"); ProgressView(value: 0.5) }.tell("h") })),
    ("scroll grows", "stack: 0 900, wide: 0 900", AnyView(Grow())),
    ("scroll limit", "frame: 250 400, wide: 250 400", AnyView(ScrollView { VStack { Wide().tell("wide") }.frame(maxWidth: 400).tell("frame") })),
    ("limit wide", "frame: 250 400, wide: 250 400", AnyView(VStack { VStack { Wide().tell("wide") }.frame(maxWidth: 400).tell("frame") })),
    ("limit narrow", "frame: 250 400, a: middle", AnyView(VStack { VStack { Text("a").tell("a") }.frame(maxWidth: 400).tell("frame") })),
    ("limit leading", "frame: 250 400, a: 250", AnyView(VStack { VStack { Text("a").tell("a") }.frame(maxWidth: 400, alignment: .leading).tell("frame") })),
    ("limit text", "frame: 250 400", AnyView(VStack { Text("a").frame(maxWidth: 400).tell("frame") })),
    ("limit row", "one: 0 200, two: 200 700", AnyView(HStack(spacing: 0) { Wide().frame(maxWidth: 200).tell("one"); Wide().tell("two") })),
    ("limit row two", "one: 0 450, two: 450 450", AnyView(HStack(spacing: 0) { Wide().frame(maxWidth: 600).tell("one"); Wide().frame(maxWidth: 600).tell("two") })),
    ("limit small", "frame: 325 250", AnyView(VStack { Wide().frame(maxWidth: 400).tell("frame") }.frame(width: 250))),
    ("limit height", "frame: 0 900 200, t: middle", AnyView(VStack(spacing: 0) { Color.red.frame(maxHeight: 200).tell("frame"); Text("t").tell("t") })),
    ("limit field", "field: 300 300", AnyView(VStack { TextField("x", text: .constant("")).frame(maxWidth: 300).tell("field") })),
    ("limit button", "label: 300 300", AnyView(VStack { Button { } label: { Text("x").frame(maxWidth: 300).tell("label") }.tell("button") })),
    ("limit list in stack", "list: 300 300 500", AnyView(VStack { List { Text("x") }.frame(maxWidth: 300).tell("list") })),
    ("told in a frame", "red: 300 300 500", AnyView(Color.red.frame(maxWidth: 300).tell("red"))),
    ("told in a fixed frame", "a: middle", AnyView(VStack { Text("a").tell("a").frame(width: 400, height: 50) })),
    ("told in padding", "red: 20 860 460", AnyView(Color.red.tell("red").padding(20))),
]

extension GTK4LiveBackendTests {
    @Test("Frames with a greatest size, and what is narrower than its ScrollView, are where macOS has them")
    func liveLimits() async throws {
        for (name, expected, view) in limitCases {
            seen = [:]
            let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
            guard backend.isLiveDisplayActive else { return }
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(view.frame(width: 900, height: 500))
            defer { reconciler.unmount() }
            func isRight(_ part: String) -> Bool {
                let words = part.split(separator: ":")
                guard let place = seen[String(words[0])] else { return false }
                if words[1] == " middle" { return place.width < 200 && abs(place.midX - 450) <= 1 }
                let numbers = words[1].split(separator: " ").compactMap { Double($0) }
                return zip(numbers, [place.minX, place.width, place.height]).allSatisfy { abs($0 - $1) <= 1 }
            }
            let parts = expected.components(separatedBy: ", ")
            await backend.withLiveTestWindow(width: 900, height: 500) {
                for _ in 0..<200 where !parts.allSatisfy(isRight) || (name == "scroll grows" && seen["wide"] == nil) {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(10))
                }
            }
            for part in parts { #expect(isRight(part), "\(name): \(part), not \(seen)") }
        }
    }
}
#endif
