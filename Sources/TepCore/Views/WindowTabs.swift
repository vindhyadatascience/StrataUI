// Documents as tabs in the window's title bar. SwiftUI leaves these to the system, so this is TepUI's own.

import Foundation

/// A document in the tab strip of its window.
public struct WindowTab<ID: Hashable>: Identifiable {
    public let id: ID
    public let title: String
    public let isClosable: Bool

    nonisolated public init(id: ID, title: String, isClosable: Bool = true) { (self.id, self.title, self.isClosable) = (id, title, isClosable) }
}

/// What a host needs to draw the strip. What happens in it comes back as the text of a text change: "select key",
/// "close key", or "move key index", with the index that the tab has afterwards. A click is the button for a new tab.
public struct WindowTabsDescriptor: Equatable, Hashable, Sendable, Codable {
    public struct Tab: Equatable, Hashable, Sendable, Codable {
        public var key: String
        public var title: String
        public var isClosable: Bool
    }

    public var tabs: [Tab]
    public var selected: String?
    public var canAdd: Bool
    public var canMove: Bool
}

extension View {
    /// The window's documents as tabs in its title bar, above the menus. Give it to what fills the window. The app keeps the list and shows what is
    /// selected; each action is a wish, and the strip goes back to what the app says if nothing comes of it.
    ///
    /// On Linux the strip is below the title bar, on Android above the content. There a finger holds a tab to move it.
    public func windowTabs<ID: Hashable>(
        _ tabs: [WindowTab<ID>], selection: Binding<ID>,
        add: (@MainActor () -> Void)? = nil, close: (@MainActor (ID) -> Void)? = nil,
        move: (@MainActor (_ id: ID, _ index: Int) -> Void)? = nil
    ) -> some View {
        #if !os(Windows) && !os(Linux) && !os(Android)
        _hasNoEffectYet()
        #endif
        return _WindowTabsView(content: self, tabs: tabs, selection: selection, add: add, close: close, move: move)
    }
}

struct _WindowTabsView<Content: View, ID: Hashable>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let content: Content
    let tabs: [WindowTab<ID>]
    let selection: Binding<ID>
    let add: (@MainActor () -> Void)?
    let close: (@MainActor (ID) -> Void)?
    let move: (@MainActor (ID, Int) -> Void)?

    func _reconcile(into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext) {
        // A key only has to tell the tabs of this strip apart while the app runs.
        func key(_ id: ID) -> String { String(UInt(bitPattern: id.hashValue), radix: 16) }

        var props = WidgetProperties()
        props.gestureKind = "windowTabs"
        props.windowTabs = WindowTabsDescriptor(
            tabs: tabs.map { .init(key: key($0.id), title: $0.title, isClosable: $0.isClosable && close != nil) },
            selected: tabs.contains { $0.id == selection.wrappedValue } ? key(selection.wrappedValue) : nil,
            canAdd: add != nil, canMove: move != nil
        )
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node, descriptor: WidgetDescriptor(kind: .group, properties: props), action: add,
            textChanged: { wish in
                let words = wish.split(separator: " ").map(String.init)
                guard words.count > 1, let tab = tabs.first(where: { key($0.id) == words[1] }) else { return }
                switch words[0] {
                case "select": if selection.wrappedValue != tab.id { selection.wrappedValue = tab.id }
                case "close": if tab.isClosable { close?(tab.id) }
                case "move": if words.count > 2, let index = Int(words[2]), tabs.indices.contains(index) { move?(tab.id, index) }
                default: break
                }
            }
        )
        let id = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: content, existing: node.childrenByIdentity[id], identity: id,
            environment: environment, modifiers: ModifierContext(), parent: node
        )
        reconciler.attachChildren([child], to: node)
    }
}
