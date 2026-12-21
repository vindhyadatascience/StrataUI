import Foundation

// Non-Apple Foundation convenience polyfills matching Apple iOS 16+ / macOS 13+ Foundation APIs
// so unmodified SwiftUI apps compile cleanly across Android, Linux, and Windows.

#if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
public extension URL {
    nonisolated static var applicationSupportDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
    }

    nonisolated static var cachesDirectory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
    }

    nonisolated static var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
    }

    nonisolated static var downloadsDirectory: URL {
        FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? documentsDirectory
    }

    nonisolated static var desktopDirectory: URL {
        FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
            ?? documentsDirectory
    }

    nonisolated static var libraryDirectory: URL {
        FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first
            ?? applicationSupportDirectory
    }

    nonisolated static var temporaryDirectory: URL {
        FileManager.default.temporaryDirectory
    }

    nonisolated static var homeDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
    }

    nonisolated func startAccessingSecurityScopedResource() -> Bool {
        true
    }

    nonisolated func stopAccessingSecurityScopedResource() {}
}

/// Passthrough `autoreleasepool` polyfill for non-Objective-C platforms (Android, Linux, Windows).
@inlinable
public func autoreleasepool<Result>(invoking body: () throws -> Result) rethrows -> Result {
    try body()
}

/// Pure-Swift `UndoManager` compatibility class for non-Apple hosts (Android, Linux, Windows).
open class UndoManager: @unchecked Sendable {
    private struct Action {
        var name: String
        var perform: () -> Void
    }

    private var undoStack: [Action] = []
    private var redoStack: [Action] = []
    private var pendingActionName: String = ""
    public var isUndoing: Bool = false
    public var isRedoing: Bool = false
    public var levelsOfUndo: Int = 0
    public var groupsByEvent: Bool = true

    nonisolated public init() {}

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }
    public var undoActionName: String { undoStack.last?.name ?? "" }
    public var redoActionName: String { redoStack.last?.name ?? "" }

    public func setActionName(_ actionName: String) {
        pendingActionName = actionName
        if !undoStack.isEmpty {
            undoStack[undoStack.count - 1].name = actionName
        }
    }

    public func registerUndo<TargetType: AnyObject>(
        withTarget target: TargetType,
        handler: @escaping (TargetType) -> Void
    ) {
        let action = Action(name: pendingActionName) { [weak target] in
            if let target { handler(target) }
        }
        if isUndoing {
            redoStack.append(action)
        } else {
            if !isRedoing { redoStack.removeAll() }
            undoStack.append(action)
            if levelsOfUndo > 0 && undoStack.count > levelsOfUndo {
                undoStack.removeFirst(undoStack.count - levelsOfUndo)
            }
        }
    }

    public func undo() {
        guard let action = undoStack.popLast() else { return }
        isUndoing = true
        defer { isUndoing = false }
        action.perform()
    }

    public func redo() {
        guard let action = redoStack.popLast() else { return }
        isRedoing = true
        defer { isRedoing = false }
        action.perform()
    }

    public func removeAllActions() {
        undoStack.removeAll()
        redoStack.removeAll()
    }

    public func removeAllActions(withTarget target: Any) {
        _ = target
        removeAllActions()
    }
}
#endif
