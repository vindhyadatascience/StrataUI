// One update for each animation, as in SwiftUI.

/// A change of a view's state that can be taken back for a moment.
@MainActor
protocol _StateWrite {
    func undo()
    func redo()
    /// This one and a later one of the same state, as one.
    func followed(by later: any _StateWrite) -> any _StateWrite
}

/// Changes one after the other with the same animation, or without one.
struct _UpdateRun {
    var transaction: Transaction
    var nodes: [UInt64: ViewNode] = [:]
    /// One for each state, so that a loop that fills an array doesn't keep all it was on the way.
    var writes: [ObjectIdentifier: any _StateWrite] = [:]
}

/// What has changed since the last update.
///
/// SwiftUI makes an update for each run of changes with equal transactions, after the code that made them, and views see
/// only the changes up to their update's. So `withAnimation { isOpen = true }; text = ""` moves what depends on `isOpen`
/// and nothing else. Values of `@State` are held back for that; those of models and stores are the last ones in each.
@MainActor
struct _UpdateRuns {
    private var runs: [_UpdateRun] = []

    private mutating func withRun(_ change: (inout _UpdateRun) -> Void) {
        let current = TepAnimationContext.shared.currentTransaction
        if let last = runs.last, last.transaction == current ?? Transaction() {
            // The later one can have other values of the app's.
            if let current { runs[runs.count - 1].transaction = current }
        } else {
            runs.append(_UpdateRun(transaction: current ?? Transaction()))
        }
        change(&runs[runs.count - 1])
    }

    mutating func note(_ node: ViewNode) { withRun { $0.nodes[node.nodeID] = node } }

    mutating func note(_ write: any _StateWrite, of state: AnyObject) {
        withRun { run in
            let id = ObjectIdentifier(state)
            run.writes[id] = run.writes[id]?.followed(by: write) ?? write
        }
    }

    mutating func take() -> [_UpdateRun] {
        defer { runs = [] }
        return runs
    }
}
