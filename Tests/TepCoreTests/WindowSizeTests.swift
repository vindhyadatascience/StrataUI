import Foundation
import Testing
@testable import TepCore

/// A resized window evaluates the views that read its size, and no others.
@Suite("Window size", .serialized)
@MainActor
struct WindowSizeTests {
    @MainActor
    final class Counts {
        var values: [String: Int] = [:]
        func add(_ name: String) { values[name, default: 0] += 1 }
        func take() -> [String: Int] {
            defer { values = [:] }
            return values
        }
    }

    struct Plain<Content: View>: View {
        let name: String
        let counts: Counts
        @ViewBuilder var content: Content
        var body: some View {
            let _ = counts.add(name)
            content
        }
    }

    struct Reader: View {
        let counts: Counts
        @Environment(\.viewportSize) private var size
        var body: some View {
            let _ = counts.add("reader")
            Text(verbatim: "\(Int(size.width))x\(Int(size.height))")
        }
    }

    private func texts(_ backend: MockBackend) -> Set<String> {
        Set(backend.widgets.values.compactMap(\.descriptor.properties.text))
    }

    private func mounted<V: View>(_ view: V) -> (MockBackend, Reconciler) {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.setViewportSize(CGSize(width: 900, height: 700))
        reconciler.mount(view)
        return (backend, reconciler)
    }

    @Test("Only a view that reads the size is evaluated, once for each size")
    func onlyReaders() {
        let counts = Counts()
        let (backend, reconciler) = mounted(Plain(name: "root", counts: counts) {
            VStack {
                Plain(name: "sibling", counts: counts) { Text("still") }
                Reader(counts: counts)
            }
        })
        #expect(texts(backend).contains("900x700"))
        _ = counts.take()
        for width in [910.0, 920, 930] {
            reconciler.setViewportSize(CGSize(width: width, height: 700))
            #expect(texts(backend).contains("\(Int(width))x700"))
            #expect(counts.take() == ["reader": 1])
        }
        reconciler.setViewportSize(CGSize(width: 930, height: 700))
        #expect(counts.take() == [:])
    }

    @Test("A new size class still reaches every view")
    func sizeClass() {
        struct Class: View {
            @Environment(\.horizontalSizeClass) private var width
            var body: some View { Text(width == .compact ? "compact" : "regular") }
        }
        let (backend, reconciler) = mounted(VStack { Class() })
        #expect(texts(backend).contains("regular"))
        reconciler.setViewportSize(CGSize(width: 400, height: 700))
        #expect(texts(backend).contains("compact"))
        reconciler.setViewportSize(CGSize(width: 900, height: 700))
        #expect(texts(backend).contains("regular"))
    }

    @Test("A reader inside a reader is evaluated once")
    func nestedReaders() {
        struct Outer: View {
            let counts: Counts
            @Environment(\.viewportSize) private var size
            var body: some View {
                let _ = counts.add("outer")
                VStack {
                    Text(verbatim: "outer \(Int(size.width))")
                    Reader(counts: counts)
                }
            }
        }
        let counts = Counts()
        let (backend, reconciler) = mounted(Outer(counts: counts))
        _ = counts.take()
        reconciler.setViewportSize(CGSize(width: 950, height: 700))
        #expect(counts.take() == ["outer": 1, "reader": 1])
        #expect(texts(backend).isSuperset(of: ["outer 950", "950x700"]))
    }

    @Test("Frames relative to the window, and views that fit it, follow it")
    func builtins() {
        let (backend, reconciler) = mounted(VStack {
            Text("half").containerRelativeFrame(.horizontal) { width, _ in width / 2 }
            ViewThatFits {
                Color.red.frame(width: 800, height: 10).accessibilityLabel("wide")
                Text("narrow")
            }
        })
        func half() -> Double? {
            backend.widgets.values.compactMap { $0.descriptor.properties.frame?.width }.first { $0 != 800 }
        }
        #expect(half() == 450)
        #expect(!texts(backend).contains("narrow"))
        reconciler.setViewportSize(CGSize(width: 700, height: 700))
        #expect(half() == 350)
        #expect(texts(backend).contains("narrow"))
    }

    @Test("What a candidate reads while it is measured counts for the view that measures it")
    func measuredCandidate() {
        struct Half: View {
            @Environment(\.viewportSize) private var size
            var body: some View { Color.red.frame(width: size.width / 2, height: 10) }
        }
        let (backend, reconciler) = mounted(ViewThatFits(in: .horizontal) {
            Half()
            Text("fallback")
        }.frame(width: 460))
        #expect(!texts(backend).contains("fallback"))
        reconciler.setViewportSize(CGSize(width: 1000, height: 700))
        #expect(texts(backend).contains("fallback"))
        reconciler.setViewportSize(CGSize(width: 800, height: 700))
        #expect(!texts(backend).contains("fallback"))
    }

    @Test("A size that a view set for its content stays")
    func ownSize() {
        let counts = Counts()
        let (backend, reconciler) = mounted(Reader(counts: counts).environment(\.viewportSize, CGSize(width: 300, height: 200)))
        _ = counts.take()
        reconciler.setViewportSize(CGSize(width: 950, height: 700))
        #expect(texts(backend).contains("300x200"))
        #expect(counts.take() == [:])
    }

    @Test("A size given to the root is the first, until the window has one")
    func initialSize() {
        var environment = EnvironmentValues()
        environment.viewportSize = CGSize(width: 640, height: 480)
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend, environment: environment)
        reconciler.mount(Reader(counts: Counts()))
        #expect(texts(backend).contains("640x480"))
        reconciler.setViewportSize(CGSize(width: 1000, height: 600))
        #expect(texts(backend).contains("1000x600"))
        reconciler.rootEnvironment.viewportSize = CGSize(width: 1, height: 1)
        reconciler.setViewportSize(CGSize(width: 1100, height: 600))
        #expect(texts(backend).contains("1100x600"))
    }

    @Test("A handler reads the size of now")
    func handler() {
        @MainActor final class Seen { var width = 0.0 }
        struct Press: View {
            let seen: Seen
            @Environment(\.viewportSize) private var size
            var body: some View { Button("Go") { seen.width = Double(size.width) } }
        }
        let seen = Seen()
        let (backend, reconciler) = mounted(Press(seen: seen))
        reconciler.setViewportSize(CGSize(width: 960, height: 700))
        let button = backend.widgets.first { $0.value.descriptor.kind == .button }?.key
        backend.tap(button!)
        #expect(seen.width == 960)
    }
}
