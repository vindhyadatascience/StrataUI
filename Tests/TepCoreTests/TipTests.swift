import Foundation
import Testing
@testable import TepCore
@testable import TepTipKit

// Tips as apps write them.

private struct PlainTip: Tip {
    var title: Text { Text(verbatim: "Hold to sort") }
    var message: Text? { Text(verbatim: "Then drag") }
    var image: Image? { Image(systemName: "star") }
    var actions: [Action] {
        Action(id: "more", title: "Learn more")
        Action(id: "off", title: "Not now")
    }
}

private struct RuledTip: Tip {
    @Parameter static var isLoggedIn: Bool = false
    @Parameter(.transient) static var visits: Int = 0
    static let opened = Event(id: "opened")
    static let bought = Tips.Event<Purchase>(id: "bought")

    struct Purchase: Codable, Sendable { var kind: String }

    var title: Text { Text(verbatim: "Ruled") }
    var rules: [Rule] {
        // Logged in.
        #Rule(Self.$isLoggedIn) { $0 == true }
        #Rule(Self.opened) { $0.donations.donatedWithin(.day).count >= 2 }
        #Rule(Self.bought, Self.$visits) { bought, visits in
            bought.donations.filter { $0.kind == "tea" }.isEmpty && visits < 3
        }
    }
}

private struct OnceTip: Tip {
    var title: Text { Text(verbatim: "Once") }
    var options: [any TipOption] {
        MaxDisplayCount(1)
        Tips.IgnoresDisplayFrequency(true)
    }
}

private struct ShortTip: Tip {
    var title: Text { Text(verbatim: "Short") }
    var options: [Option] { [MaxDisplayDuration(0.05)] }
}

/// The store is the app's, so one test at a time.
@Suite("TipKit stand-in", .serialized) @MainActor
final class TipTests {
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tips-\(UUID().uuidString)")
    private let backend = MockBackend(autoFlush: true)
    private lazy var reconciler = Reconciler(backend: backend)

    init() { TipStore.shared.forgetForTests() }
    deinit { try? FileManager.default.removeItem(at: folder) }

    private func start(_ more: Tips.ConfigurationOption...) throws {
        try Tips.configure([.datastoreLocation(.url(folder))] + more)
    }

    private var texts: [String] {
        reconciler.flushIfNeeded()
        return backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text)
    }

    @Test("A tip shows once tips are configured, and closing it puts it away for good")
    func closing() throws {
        reconciler.mount(VStack { TipView(PlainTip(), arrowEdge: .bottom); Text(verbatim: "page") })
        #expect(texts == ["page"])
        try start()
        #expect(texts.contains("Hold to sort") && texts.contains("Then drag"))
        let close = try #require(backend.findWidgets { $0.descriptor.properties.accessibilityLabel == "Close" }.first)
        backend.tap(close.handle)
        #expect(texts == ["page"])
        #expect(PlainTip().status == .invalidated(.tipClosed))
        #expect(throws: TipKitError.tipsDatastoreAlreadyConfigured) { try Tips.configure() }

        TipStore.shared.forgetForTests() // the app starts again
        #expect(PlainTip().status == .pending)
        try start()
        #expect(PlainTip().status == .invalidated(.tipClosed))
    }

    @Test("Actions reach the view that shows the tip")
    func actions() throws {
        try start()
        var performed: [String] = []
        reconciler.mount(TipView(PlainTip()) { action in performed.append("\(action.id) \(action.index ?? -1)") })
        _ = texts
        for button in backend.findWidgets(where: { $0.descriptor.kind == .button && $0.descriptor.properties.accessibilityLabel != "Close" }) {
            backend.tap(button.handle)
        }
        #expect(performed == ["more 0", "off 1"])
    }

    @Test("Rules follow parameters and events, which are kept")
    func rules() async throws {
        try start()
        reconciler.mount(TipView(RuledTip()))
        RuledTip.isLoggedIn = true
        await RuledTip.opened.donate()
        #expect(texts.isEmpty)
        await RuledTip.opened.donate()
        #expect(texts == ["Ruled"])
        RuledTip.visits = 3
        #expect(texts.isEmpty)
        RuledTip.visits = 1
        await RuledTip.bought.donate(.init(kind: "tea"))
        #expect(texts.isEmpty)

        TipStore.shared.forgetForTests()
        #expect(!RuledTip.isLoggedIn)
        try start()
        #expect(RuledTip.isLoggedIn && RuledTip.visits == 0)
        #expect(RuledTip.opened.donations.count == 2 && RuledTip.bought.donations.first?.kind == "tea")
    }

    @Test("Options: how often, how long, and how soon after another tip")
    func options() async throws {
        try start(.displayFrequency(.daily))
        reconciler.mount(TipView(OnceTip()))
        #expect(texts == ["Once"])
        #expect(PlainTip().status == .pending && OnceTip().status == .available)
        reconciler.update(TipView(nil))
        _ = texts
        #expect(OnceTip().status == .invalidated(.displayCountExceeded))

        TipStore.shared.forgetForTests()
        try start()
        reconciler.update(TipView(ShortTip()))
        _ = texts
        for _ in 0..<400 where ShortTip().status == .available { try await Task.sleep(for: .milliseconds(5)) }
        #expect(ShortTip().status == .invalidated(.displayDurationExceeded))
    }

    @Test("A popover tip opens by itself, and a group shows one tip after the other")
    func popoverAndGroup() async throws {
        try start()
        let group = TipGroup(.ordered) { PlainTip(); OnceTip() }
        struct Screen: View {
            let group: TipGroup
            var body: some View { Text(verbatim: "page").popoverTip(group.currentTip, arrowEdge: .top) }
        }
        reconciler.mount(Screen(group: group))
        #expect(texts.contains("Hold to sort"))
        #expect(backend.findFirst(kind: .popover)?.descriptor.properties.isPresented == true)
        PlainTip().invalidate(reason: .actionPerformed)
        #expect(texts.contains("Once") && !texts.contains("Hold to sort"))

        var statuses: [Tips.Status] = []
        let updates = OnceTip().statusUpdates
        OnceTip().invalidate(reason: .tipClosed)
        for await status in updates {
            statuses.append(status)
            if statuses.count == 2 { break }
        }
        #expect(statuses == [.available, .invalidated(.tipClosed)])
        Tips.showAllTipsForTesting()
        #expect(OnceTip().shouldDisplay)
    }

    @Test("Popovers take the anchors and edges of SwiftUI")
    func popoverForms() {
        reconciler.mount(VStack {
            Text(verbatim: "a").popover(isPresented: .constant(true), arrowEdge: .bottom) { Text(verbatim: "b") }
            Text(verbatim: "c").popover(isPresented: .constant(true), attachmentAnchor: .point(.top)) { Text(verbatim: "d") }
        })
        #expect(backend.findWidgets { $0.descriptor.kind == .popover }.count == 2)
    }
}
