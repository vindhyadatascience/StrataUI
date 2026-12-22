import Testing
@testable import TepCore

@Suite("Size classes") @MainActor
struct SizeClassTests {
    private struct Page: View {
        @Environment(\.horizontalSizeClass) private var horizontal: UserInterfaceSizeClass?
        @Environment(\.verticalSizeClass) private var vertical
        private var layout: String {
            switch (horizontal, vertical) {
            case (.compact, .regular): "phone"
            case (.regular, _): "wide"
            default: "other"
            }
        }
        var body: some View {
            Text(verbatim: "\(layout) \(horizontal == .compact) \((vertical ?? .compact) == .regular) \(horizontal.map { "\($0)" } ?? "none")")
        }
    }

    @Test("They are optional, as in SwiftUI, and always set")
    func optional() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(Page())
        func text() -> String? { backend.rootHandle.flatMap { backend.widgets[$0]?.descriptor.properties.text } }
        #expect(text() == "wide false true regular")
        reconciler.setSizeClasses(horizontal: .compact, vertical: .regular)
        #expect(text() == "phone true true compact")
    }

    private struct NameKey: EnvironmentKey {
        static let defaultValue: String? = "default"
    }

    @Test("An optional environment value has its default until it is set, also to nil")
    func optionalDefault() {
        var environment = EnvironmentValues()
        #expect(environment[NameKey.self] == "default")
        environment[NameKey.self] = "set"
        #expect(environment[NameKey.self] == "set")
        environment[NameKey.self] = nil
        #expect(environment[NameKey.self] == nil)
    }
}
