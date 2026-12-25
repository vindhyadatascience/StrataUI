import Foundation

#if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
public typealias UndoManager = TepUndoManager
#endif

/// `UndoManager` where Foundation has none.
///
/// What is registered while the app handles one event is undone together, unless `groupsByEvent` is false.
/// It is meant for one thread, as Foundation's is.
open class TepUndoManager: @unchecked Sendable {
    private struct Action {
        let target: ObjectIdentifier
        let perform: () -> Void
    }

    private struct Group {
        var name = ""
        var actions: [Action] = []
    }

    private var undoStack: [Group] = []
    private var redoStack: [Group] = []
    /// Groups that were begun, each in the one before it.
    private var open: [Group] = []
    /// Whether the first of them was begun for the event, and ends with it.
    private var isEventGroupOpen = false
    private var event = 0
    private var disabledCount = 0
    public private(set) var isUndoing = false
    public private(set) var isRedoing = false
    /// 0 is for no limit.
    public var levelsOfUndo = 0 { didSet { trim() } }
    public var groupsByEvent = true

    /// Brings the views up to date while an undo still counts as one: what `onChange(of:)` registers then is for Redo.
    package var settle: (() -> Void)?
    package var onChange: (() -> Void)?

    nonisolated public init() {}

    open var canUndo: Bool { !undoStack.isEmpty || open.contains { !$0.actions.isEmpty } }
    open var canRedo: Bool { !redoStack.isEmpty }
    open var groupingLevel: Int { open.count }
    open var isUndoRegistrationEnabled: Bool { disabledCount == 0 }

    open var undoActionName: String { open.first { !$0.name.isEmpty }?.name ?? (open.isEmpty ? undoStack.last?.name : nil) ?? "" }
    open var redoActionName: String { redoStack.last?.name ?? "" }
    open var undoMenuItemTitle: String { undoMenuTitle(forUndoActionName: undoActionName) }
    open var redoMenuItemTitle: String { redoMenuTitle(forUndoActionName: redoActionName) }
    open func undoMenuTitle(forUndoActionName actionName: String) -> String { actionName.isEmpty ? "Undo" : "Undo \(actionName)" }
    open func redoMenuTitle(forUndoActionName actionName: String) -> String { actionName.isEmpty ? "Redo" : "Redo \(actionName)" }

    open func disableUndoRegistration() { disabledCount += 1 }
    open func enableUndoRegistration() { disabledCount = max(0, disabledCount - 1) }

    open func setActionName(_ actionName: String) {
        if !open.isEmpty {
            open[0].name = actionName
        } else if !undoStack.isEmpty {
            undoStack[undoStack.count - 1].name = actionName
        }
        onChange?()
    }

    public func registerUndo<TargetType: AnyObject>(withTarget target: TargetType, handler: @escaping (TargetType) -> Void) {
        guard isUndoRegistrationEnabled else { return }
        let action = Action(target: ObjectIdentifier(target)) { [weak target] in
            if let target { handler(target) }
        }
        if !isUndoing, !isRedoing { redoStack.removeAll() }
        if !open.isEmpty {
            open[open.count - 1].actions.append(action)
        } else {
            open.append(Group(actions: [action]))
            if groupsByEvent { endGroupAfterEvent() } else { endUndoGrouping() }
        }
        onChange?()
    }

    private func endGroupAfterEvent() {
        isEventGroupOpen = true
        event += 1
        Task { @MainActor [weak self, event] in
            guard let self, self.event == event else { return }
            self.endEventGroup()
        }
    }

    private func endEventGroup() {
        guard isEventGroupOpen, open.count == 1 else { return }
        endUndoGrouping()
    }

    open func beginUndoGrouping() {
        if open.isEmpty, groupsByEvent, !isUndoing, !isRedoing {
            open.append(Group())
            endGroupAfterEvent()
        }
        open.append(Group())
    }

    open func endUndoGrouping() {
        guard let group = open.popLast() else { return }
        if let outer = open.indices.last {
            open[outer].actions += group.actions
            if open[outer].name.isEmpty { open[outer].name = group.name }
            // The event is over, and only this group kept its own open.
            return
        }
        isEventGroupOpen = false
        guard !group.actions.isEmpty else { return }
        if isUndoing { redoStack.append(group) } else { undoStack.append(group) }
        trim()
        onChange?()
    }

    private func trim() {
        guard levelsOfUndo > 0 else { return }
        undoStack.removeFirst(max(0, undoStack.count - levelsOfUndo))
        redoStack.removeFirst(max(0, redoStack.count - levelsOfUndo))
    }

    open func undo() {
        endEventGroup()
        undoNestedGroup()
    }

    open func undoNestedGroup() {
        guard !isUndoing, !isRedoing, open.isEmpty, let group = undoStack.popLast() else { return }
        isUndoing = true
        run(group)
        isUndoing = false
        onChange?()
    }

    open func redo() {
        endEventGroup()
        guard !isUndoing, !isRedoing, open.isEmpty, let group = redoStack.popLast() else { return }
        isRedoing = true
        run(group)
        isRedoing = false
        onChange?()
    }

    /// What this registers goes in one group with the same name.
    private func run(_ group: Group) {
        open.append(Group(name: group.name))
        for action in group.actions.reversed() { action.perform() }
        settle?()
        while !open.isEmpty { endUndoGrouping() }
    }

    open func removeAllActions() {
        (undoStack, redoStack, open, isEventGroupOpen, disabledCount) = ([], [], [], false, 0)
        onChange?()
    }

    open func removeAllActions(withTarget target: Any) {
        let id = ObjectIdentifier(target as AnyObject)
        func remaining(_ groups: [Group]) -> [Group] {
            groups.map { Group(name: $0.name, actions: $0.actions.filter { $0.target != id }) }
        }
        undoStack = remaining(undoStack).filter { !$0.actions.isEmpty }
        redoStack = remaining(redoStack).filter { !$0.actions.isEmpty }
        open = remaining(open)
        onChange?()
    }
}

/// Undo and Redo for the document in a window, and what its menu shows of them.
@MainActor
@Observable
final class _DocumentUndo {
    @ObservationIgnored let manager = UndoManager()
    @ObservationIgnored weak var reconciler: Reconciler?
    private(set) var canUndo = false
    private(set) var canRedo = false
    private(set) var undoTitle = "Undo"
    private(set) var redoTitle = "Redo"

    init() {
        #if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
        // The app registers and undoes on the main thread.
        manager.settle = { [weak self] in MainActor.assumeIsolated { self?.reconciler?.flushIfNeeded() } }
        manager.onChange = { [weak self] in
            if Thread.isMainThread {
                MainActor.assumeIsolated { self?.update() }
            } else {
                Task { @MainActor in self?.update() }
            }
        }
        #else
        // Tests alone run here, and Foundation's doesn't tell when it changes.
        (canUndo, canRedo) = (true, true)
        #endif
    }

    func update() {
        if canUndo != manager.canUndo { canUndo = manager.canUndo }
        if canRedo != manager.canRedo { canRedo = manager.canRedo }
        if undoTitle != manager.undoMenuItemTitle { undoTitle = manager.undoMenuItemTitle }
        if redoTitle != manager.redoMenuItemTitle { redoTitle = manager.redoMenuItemTitle }
    }
}

/// Tells the undo manager of a window what updates its views.
struct _UndoSettling: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let undo: _DocumentUndo
    let content: AnyView

    func _reconcile(into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext) {
        undo.reconciler = reconciler
        let id = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: content, existing: node.childrenByIdentity[id], identity: id, environment: environment, modifiers: modifiers, parent: node)
        reconciler.replaceChildren(of: node, with: [child])
    }
}
