// Moves views from what they looked like to what they should look like, a frame at a time. It is
// the same on every platform; hosts only show the frames.

import Foundation

/// The changes of a widget that are going on. Each property has its own, so that something that
/// turns forever goes on turning while it fades.
struct WidgetMotion {
    struct Track {
        let field: AnimatedField
        let from: WidgetProperties
        let animation: Animation
        let start: Double
    }
    var tracks: [Track]
    /// What the host shows.
    var shown: WidgetProperties
}

/// The same for `animatableData`.
final class DataMotion<Value: VectorArithmetic> {
    var target: Value
    var running: (from: Value, animation: Animation, start: Double)?

    init(_ target: Value) { self.target = target }

    /// Nil when it is where it should be.
    func value(at time: Double) -> Value? {
        guard let running, let progress = running.animation.progress(at: time - running.start) else {
            running = nil
            return nil
        }
        var change = target - running.from
        change.scale(by: progress)
        return running.from + change
    }
}

@MainActor
final class Animator {
    private unowned let reconciler: Reconciler
    /// Tests replace this with a clock of their own.
    var clock: () -> Double = { ProcessInfo.processInfo.systemUptime }
    /// Whether frames come by themselves. Tests ask for them.
    var isAutomatic = true
    /// Nobody sees the frames of an app in the background.
    var isPaused = false { didSet { runIfNeeded() } }
    /// The time of this frame, the same for all that starts or moves in it.
    private(set) var time = 0.0

    private var moving: [UInt64: ViewNode] = [:]
    private var waiting: [UInt64: ViewNode] = [:]
    private var loop: Task<Void, Never>?

    init(reconciler: Reconciler) { self.reconciler = reconciler }

    var isRunning: Bool { !moving.isEmpty || !waiting.isEmpty }

    func beginUpdate() { time = clock() }

    /// Updates `node` again at the next frame.
    func requestFrame(for node: ViewNode) {
        waiting[node.nodeID] = node
        runIfNeeded()
    }

    func forget(_ node: ViewNode) {
        moving.removeValue(forKey: node.nodeID)
        waiting.removeValue(forKey: node.nodeID)
        node.motion = nil
        node.dataMotion = nil
    }

    // MARK: Widgets

    /// What to show of a widget that should change from `old` to `new`.
    func shown(on node: ViewNode, from old: WidgetDescriptor, to new: WidgetDescriptor) -> WidgetDescriptor {
        let animation = reconciler.transaction.disablesAnimations ? nil : reconciler.transaction.animation
        guard animation != nil || node.motion != nil, old.kind == new.kind else {
            stop(node)
            return new
        }
        let before = node.motion?.shown ?? old.properties
        var tracks = node.motion?.tracks ?? []
        for field in AnimatedField.all(for: new.kind) where !field.isSame(old.properties.values, new.properties.values) {
            tracks.removeAll { $0.field === field }
            var probe = new.properties.values
            if let animation, field.blend(before.values, new.properties.values, 0, &probe) {
                tracks.append(.init(field: field, from: before, animation: animation, start: time))
            }
        }
        guard !tracks.isEmpty else {
            stop(node)
            return new
        }
        node.motion = WidgetMotion(tracks: tracks, shown: before)
        moving[node.nodeID] = node
        runIfNeeded()
        return advance(node, to: new)
    }

    private func stop(_ node: ViewNode) {
        guard node.motion != nil else { return }
        node.motion = nil
        moving.removeValue(forKey: node.nodeID)
    }

    private func advance(_ node: ViewNode, to target: WidgetDescriptor) -> WidgetDescriptor {
        guard var motion = node.motion else { return target }
        var values = target.properties.values
        motion.tracks.removeAll { track in
            guard let progress = track.animation.progress(at: time - track.start) else { return true }
            _ = track.field.blend(track.from.values, target.properties.values, progress, &values)
            return false
        }
        // The host would animate on its own from one frame to the next.
        values.animationName = nil
        motion.shown = WidgetProperties(values)
        node.motion = motion
        if motion.tracks.isEmpty { stop(node) }
        return WidgetDescriptor(kind: target.kind, properties: motion.shown)
    }

    // MARK: Animatable

    /// `view` with its `animatableData` on the way to what it should be.
    func shown<V>(_ view: V, on node: ViewNode) -> V {
        guard let animatable = view as? any Animatable else { return view }
        return shownData(animatable, on: node) as? V ?? view
    }

    private func shownData<A: Animatable>(_ view: A, on node: ViewNode) -> A {
        guard A.AnimatableData.self != EmptyAnimatableData.self else { return view }
        let target = view.animatableData
        guard let motion = node.dataMotion as? DataMotion<A.AnimatableData> else {
            node.dataMotion = DataMotion(target)
            return view
        }
        if motion.target != target {
            let from = motion.value(at: time) ?? motion.target
            motion.target = target
            let transaction = reconciler.transaction
            motion.running = transaction.disablesAnimations ? nil : transaction.animation.map { (from, $0, time) }
        }
        guard let value = motion.value(at: time) else { return view }
        requestFrame(for: node)
        var result = view
        result.animatableData = value
        return result
    }

    // MARK: Frames

    private func runIfNeeded() {
        guard isAutomatic, !isPaused, isRunning, loop == nil else { return }
        loop = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 16_000_000)
                guard let self else { return }
                guard self.isRunning, !self.isPaused else { break }
                self.showFrame()
            }
            self?.loop = nil
        }
    }

    func showFrame() {
        reconciler.backend.scheduleFlush { [weak self] in
            guard let self else { return }
            self.time = self.clock()
            for node in Array(self.moving.values) {
                guard let handle = node.widgetHandle, let target = node.lastDescriptor else {
                    self.stop(node)
                    continue
                }
                self.reconciler.backend.updateWidget(handle, descriptor: self.advance(node, to: target))
            }
            let nodes = Array(self.waiting.values)
            self.waiting.removeAll()
            self.reconciler.update(nodes)
        }
    }
}
