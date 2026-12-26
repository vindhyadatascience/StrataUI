// `.contentTransition` for texts. While one gives way to the next, a canvas draws both; before and after that
// it is the platform's own text.

/// What is between two texts, at one moment.
struct _TextChange: TextRenderer {
    let old: [TextPiece]
    let transition: ContentTransition
    /// How far the animation is. A spring goes past 1 for a while.
    let progress: Double
    let seconds: Double
    /// Digits come from below, as for a number that grows.
    let isUp: Bool
    /// How far digits roll, and what a canvas needs on each side for it.
    var distance = 0.0
    var trailing = 0.0

    /// Each digit begins a little after the one before it, and takes this long.
    static let step = 0.06, roll = 0.3

    var displayPadding: EdgeInsets { EdgeInsets(top: distance, leading: 0, bottom: distance, trailing: trailing) }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) { draw(from: nil, to: layout, in: context) }

    func draw(from old: Text.Layout?, to new: Text.Layout, in context: GraphicsContext) {
        func characters(_ layout: Text.Layout?) -> [Text.Layout.RunSlice] {
            layout?.flatMap { line in line.flatMap { run in run.map { $0 } } } ?? []
        }
        func draw(_ slice: Text.Layout.RunSlice, x: Double = 0, y: Double = 0, opacity: Double = 1) {
            guard opacity > 0 else { return }
            var own = context
            own.opacity *= min(opacity, 1)
            own.translateBy(x: x, y: y)
            own.draw(slice)
        }
        func isSame(_ a: Text.Layout.RunSlice, _ b: Text.Layout.RunSlice) -> Bool {
            a.run.characters[a.startIndex] == b.run.characters[b.startIndex]
        }
        let (before, after) = (characters(old), characters(new))
        // What both begin with stays, and so does the end of a number.
        let shorter = min(before.count, after.count)
        var first = 0, last = 0
        if transition.name != ContentTransition.opacity.name {
            while first < shorter, isSame(before[first], after[first]) { first += 1 }
        }
        if transition.rolls {
            while last < shorter - first, isSame(before[before.count - 1 - last], after[after.count - 1 - last]) { last += 1 }
        }
        for index in after.indices where index < first || index >= after.count - last {
            let from = before[index < first ? index : index - after.count + before.count].typographicBounds.origin
            let to = after[index].typographicBounds.origin
            draw(after[index], x: (from.x - to.x) * (1 - progress), y: (from.y - to.y) * (1 - progress))
        }
        let way = isUp ? distance : -distance
        for (place, index) in (first..<before.count - last).enumerated() {
            let gone = transition.rolls ? Self.rolled(place, seconds) : progress
            draw(before[index], y: transition.rolls ? -way * gone : 0, opacity: 1 - gone)
        }
        for (place, index) in (first..<after.count - last).enumerated() {
            let come = transition.rolls ? Self.rolled(place, seconds) : progress
            draw(after[index], y: transition.rolls ? way * (1 - come) : 0, opacity: come)
        }
    }

    private static func rolled(_ place: Int, _ seconds: Double) -> Double {
        let part = min(max((seconds - Double(place) * step) / roll, 0), 1)
        return part * part * (3 - 2 * part)
    }
}

@MainActor
final class _TextChangeState {
    static let slot = 98
    private var last: (pieces: [TextPiece], value: Double?)?
    private var change: (old: [TextPiece], isUp: Bool, animation: Animation, start: Double)?

    /// What to draw now, or nil when the text is just there.
    func now(_ pieces: [TextPiece], _ transition: ContentTransition, animation: Animation?, at time: Double) -> _TextChange? {
        defer { last = (pieces, transition.value) }
        if let last, last.pieces.map(\.text) != pieces.map(\.text) {
            var isUp = !transition.countsDown
            if let old = last.value, let new = transition.value { isUp = new >= old }
            change = animation.map { (last.pieces, isUp, $0.started, time) }
        }
        guard let change else { return nil }
        let seconds = time - change.start, progress = change.animation.progress(at: seconds)
        let characters = max(pieces.reduce(0) { $0 + $1.text.count }, change.old.reduce(0) { $0 + $1.text.count })
        guard progress != nil || transition.rolls && seconds < _TextChange.roll + _TextChange.step * Double(characters) else {
            self.change = nil
            return nil
        }
        return _TextChange(old: change.old, transition: transition, progress: progress ?? 1, seconds: seconds, isUp: change.isUp)
    }
}

private struct _TextTransitionKey: EnvironmentKey {
    static let defaultValue: ContentTransition? = nil
}

extension EnvironmentValues {
    var textTransition: ContentTransition? {
        get { self[_TextTransitionKey.self] }
        set { self[_TextTransitionKey.self] = newValue }
    }
}

extension Text {
    /// The text in a node of its own, so that the platform's text and the canvas can take turns.
    @MainActor func _reconcile(
        changingBy transition: ContentTransition, _ pieces: [TextPiece], into node: ViewNode, reconciler: Reconciler,
        environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        let state = node.stateBackings[_TextChangeState.slot] as? _TextChangeState ?? _TextChangeState()
        node.stateBackings[_TextChangeState.slot] = state
        let transaction = reconciler.transaction
        let animation = transaction.disablesAnimations || environment.accessibilityReduceMotion ? nil : transaction.animation
        let styled = pieces.map { TextPiece(text: $0.text, style: $0.style.filled(from: style)) }
        let change = state.now(styled, transition, animation: animation, at: reconciler.animator.time)
        if change != nil { reconciler.animator.requestFrame(for: node) }

        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            self._reconcile(into: node, reconciler: reconciler, environment: node.environment, modifiers: modifiers)
            reconciler.propagateChildAttachmentUpward(from: node)
        }
        var inner = environment
        inner.textTransition = nil
        inner.textRenderer = change
        let childID = node.identity.appending(.slot(change == nil ? 0 : 1))
        let child = reconciler.reconcile(
            view: self, existing: node.childrenByIdentity[childID], identity: childID, environment: inner, modifiers: modifiers, parent: node)
        reconciler.replaceChildren(of: node, with: [child])
    }
}

extension [TextPiece] {
    mutating func apply(_ textCase: Text.Case?) {
        guard let textCase else { return }
        for index in indices { self[index].text = textCase == .uppercase ? self[index].text.uppercased() : self[index].text.lowercased() }
    }
}
