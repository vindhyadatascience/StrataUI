import StrataCore

/// Single-source command/action definition that powers both in-view toolbars
/// (`AdaptiveActionBar`) and desktop menu bar commands (`CommandMenuDescriptor`).
public struct AdaptiveAction: Identifiable {
    public let id: String
    public let title: String
    public let systemImage: String?
    public let shortcut: KeyboardShortcutDescriptor?
    public let helpText: String?
    public let isDisabled: Bool
    public let handler: @MainActor () -> Void

    public init(
        id: String,
        title: String,
        systemImage: String? = nil,
        shortcut: KeyboardShortcutDescriptor? = nil,
        helpText: String? = nil,
        isDisabled: Bool = false,
        handler: @escaping @MainActor () -> Void
    ) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.shortcut = shortcut
        self.helpText = helpText
        self.isDisabled = isDisabled
        self.handler = handler
    }

    public func asMenuCommandItem() -> MenuCommandItem {
        MenuCommandItem(title: title, shortcut: shortcut)
    }
}

/// Projects a list of `AdaptiveAction`s into a desktop menu descriptor (`MenuBar` / `GMenu`)
/// while the exact same list renders inline buttons in `AdaptiveActionBar`.
public extension Array where Element == AdaptiveAction {
    func asCommandMenu(title: String) -> CommandMenuDescriptor {
        CommandMenuDescriptor(
            title: title,
            items: map { $0.asMenuCommandItem() }
        )
    }
}

/// Capability-aware toolbar / command strip.
/// Automatically attaches keyboard shortcuts when `capabilities.hasKeyboardShortcuts` is true
/// and hover tooltips when `capabilities.hasPointerHover` is true.
public struct AdaptiveActionBar: View {
    @Environment(\.platformCapabilities) private var capabilities

    public let actions: [AdaptiveAction]

    public init(actions: [AdaptiveAction]) {
        self.actions = actions
    }

    public var body: some View {
        HStack(spacing: 8) {
            ForEach(actions) { action in
                actionButton(for: action)
            }
        }
    }

    @ViewBuilder
    private func actionButton(for action: AdaptiveAction) -> some View {
        if let icon = action.systemImage {
            decoratedButton(Button(action.title, systemImage: icon, action: action.handler), for: action)
        } else {
            decoratedButton(Button(action.title, action: action.handler), for: action)
        }
    }

    @ViewBuilder
    private func decoratedButton<V: View>(_ base: V, for action: AdaptiveAction) -> some View {
        if capabilities.hasKeyboardShortcuts, let shortcut = action.shortcut, let firstChar = shortcut.key.first {
            base
                .keyboardShortcut(KeyEquivalent(firstChar), modifiers: shortcut.modifiers)
                .help(capabilities.hasPointerHover ? (action.helpText ?? action.title) : "")
                .disabled(action.isDisabled)
        } else if capabilities.hasPointerHover {
            base
                .help(action.helpText ?? action.title)
                .disabled(action.isDisabled)
        } else {
            base
                .disabled(action.isDisabled)
        }
    }
}
