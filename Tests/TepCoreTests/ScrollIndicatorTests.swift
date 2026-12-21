import Foundation
@testable import TepCore
@testable import TepWinUI
import Testing

@Suite("Scroll indicators")
@MainActor
struct ScrollIndicatorTests {
    @Test("showsIndicators: false and .scrollIndicators(.hidden) reach the scroll view and the WinUI payload")
    func hiddenIndicatorsAreSent() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            VStack {
                ScrollView(.horizontal, showsIndicators: false) { Text("Init") }
                ScrollView { Text("Modifier") }.scrollIndicators(.hidden)
                ScrollView { Text("Default") }
            }
        )
        let scrollViews = backend.widgets.values
            .filter { $0.descriptor.kind == .scrollView }
            .map(\.descriptor.properties)
        #expect(scrollViews.count == 3)
        let hidden = scrollViews.filter { $0.scrollIndicatorsHidden == true }
        #expect(hidden.count == 2)
        #expect(hidden.contains { $0.scrollAxes == .horizontal })
        let payload = WinUIWidgetPayload(descriptor: WidgetDescriptor(kind: .scrollView, properties: try #require(hidden.first)))
        #expect(payload.scrollIndicatorsHidden == true)
    }
}
