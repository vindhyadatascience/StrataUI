/// What `onChange`, `onAppear` and `onDisappear` have to do after an update.
///
/// Measured on macOS, when an update swaps a view for another inside one with `.onChange`: the change comes first, though
/// it's outside, then the new view's `onAppear`, then the old one's `onDisappear`. A change that follows from another
/// comes before the views that appear, too. So what an app notes about a change is there for them.
@MainActor
struct _LifecycleActions {
    enum Occasion { case change, appearance, disappearance }

    private var changes: [@MainActor () -> Void] = []
    private var appearances: [@MainActor () -> Void] = []
    private var disappearances: [@MainActor () -> Void] = []

    mutating func add(_ action: @escaping @MainActor () -> Void, for occasion: Occasion) {
        switch occasion {
        case .change: changes.append(action)
        case .appearance: appearances.append(action)
        case .disappearance: disappearances.append(action)
        }
    }

    var isEmpty: Bool { changes.isEmpty && appearances.isEmpty && disappearances.isEmpty }

    /// Those that come next: only the changes, if there are any, as what they set can change what appears.
    mutating func next() -> [@MainActor () -> Void] {
        if !changes.isEmpty {
            defer { changes = [] }
            return changes
        }
        defer { self = Self() }
        return appearances + disappearances
    }
}
