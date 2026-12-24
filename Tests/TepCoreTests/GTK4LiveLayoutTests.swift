#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

private struct LayoutCases: View {
    private let red = Color(red: 1, green: 0, blue: 0), green = Color(red: 0, green: 1, blue: 0), blue = Color(red: 0, green: 0, blue: 1)

    var body: some View {
        VStack(spacing: 4) {
            VStack(spacing: 0) { red }.padding(.leading, 30).frame(width: 150, height: 40).background(blue).named("padding")
            VStack(alignment: .leading, spacing: 0) { red.frame(width: 40, height: 20); green.frame(width: 80, height: 20) }
                .frame(width: 200, height: 40).background(blue).named("stack")
            HStack(spacing: 0) {
                Text("Several long words that give way").background(red)
                Text("These stay whole").fixedSize(horizontal: true, vertical: false).background(green)
            }
            .frame(width: 180).background(blue).named("fixed")
            red.aspectRatio(1, contentMode: .fit).overlay(alignment: .leading) { GeometryReader { _ in green }.frame(width: 10) }
                .frame(width: 80, height: 160).background(blue).named("meter")
            red.frame(width: 40, height: 20).overlay { green.frame(width: 60, height: 60) }
                .frame(width: 100, height: 100).background(blue).named("larger")
            red.frame(width: 80, height: 60).overlay { Text("Several words here") }.named("words")
        }
    }
}

private extension View {
    func named(_ name: String) -> some View { VStack(spacing: 0) { self }.accessibilityIdentifier(name) }
}

extension GTK4LiveBackendTests {
    @Test("Frames, padding, fixed sizes and overlays: the layout cases of docs/conformance/layout.md")
    func liveLayoutCases() async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(LayoutCases())
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 300, height: 600) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            @MainActor func colors(_ name: String, _ places: (Double, Double)...) -> String {
                guard let handle = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == name })?.key else { return "none" }
                return places.map { place in
                    switch backend.liveColor(of: handle, x: place.0, y: place.1) {
                    case 0xFF0000: "red"
                    case 0x00FF00: "green"
                    case 0x0000FF: "blue"
                    case let other: String(other ?? -1, radix: 16)
                    }
                }.joined(separator: " ")
            }
            @MainActor func size(_ text: String) -> CGSize {
                backend.liveWidgets.first { $0.value.properties.text == text }.flatMap { backend.liveSize(of: $0.key) } ?? .zero
            }
            for (name, width, height) in [("padding", 150.0, 40.0), ("stack", 200, 40), ("meter", 80, 160), ("larger", 100, 100), ("words", 80, 60)] {
                let handle = try? #require(backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == name }).key
                #expect(handle.flatMap { backend.liveSize(of: $0) } == CGSize(width: width, height: height), "\(name)")
            }
            #expect(colors("padding", (0.1, 0.5), (0.25, 0.5), (0.97, 0.5)) == "blue red red")
            #expect(colors("stack", (0.2, 0.25), (0.4, 0.25), (0.6, 0.25), (0.6, 0.75), (0.8, 0.75)) == "blue red blue green blue")
            #expect(size("These stay whole").height < size("Several long words that give way").height)
            #expect(colors("fixed", (0.99, 0.42), (0.99, 0.1), (0.35, 0.97)) == "green blue red")
            #expect(colors("meter", (0.05, 0.2), (0.05, 0.3), (0.05, 0.7), (0.05, 0.8), (0.5, 0.5)) == "blue green green blue red")
            #expect(colors("larger", (0.1, 0.5), (0.25, 0.25), (0.75, 0.75), (0.9, 0.5)) == "blue green green blue")
            #expect(size("Several words here").width <= 80 && size("Several words here").height > 25)
        }
    }
}
#endif
