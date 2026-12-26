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
        /// How fast it moved already, in parts of the way a second.
        var speed = 0.0

        func progress(at time: Double) -> Double? { animation.progress(at: time - start, speed: speed) }
    }
    var tracks: [Track]
    /// What the host shows.
    var shown: WidgetProperties
}

/// The same for `animatableData`.
final class DataMotion<Value: VectorArithmetic> {
    var target: Value
    private var running: (from: Value, animation: Animation, start: Double, speed: Value)?

    init(_ target: Value) { self.target = target }

    /// Nil when it is where it should be.
    func value(at time: Double) -> Value? {
        guard let running else { return nil }
        let way = target - running.from
        let progress = running.animation.progress(at: time - running.start)
        let push = running.speed == .zero ? nil : running.animation.push(at: time - running.start)
        if progress == nil {
            let left = (push?.bound ?? 0) * running.speed.magnitudeSquared.squareRoot()
            if left <= 0.001 * way.magnitudeSquared.squareRoot() || (push?.bound ?? 0) < 1e-5 {
                self.running = nil
                return nil
            }
        }
        var result = way
        result.scale(by: progress ?? 1)
        result = running.from + result
        if let push {
            var moved = running.speed
            moved.scale(by: push.value)
            result += moved
        }
        return result
    }

    func change(to target: Value, with animation: Animation?, at time: Double) {
        if let running, let merged = animation?.merged(with: running.animation, at: time - running.start) {
            self.target = target
            self.running = (running.from, merged, running.start, .zero)
            return
        }
        let from = value(at: time) ?? self.target
        var speed = Value.zero
        if running != nil, let next = value(at: time + 1e-4) {
            speed = next - from
            speed.scale(by: 1e4)
        }
        self.target = target
        running = animation.map { (from, $0.started, time, speed) }
    }
}

@MainActor
final class Animator {
    private unowned let reconciler: Reconciler
    /// Tests replace this with a clock of their own.
    var clock: () -> Double = Uptime.now
    /// Whether frames come by themselves. Tests ask for them.
    var isAutomatic = true
    /// Nobody sees the frames of an app in the background.
    var isPaused = false { didSet { if isPaused { leaveDisplay() }; runIfNeeded() } }
    /// The time of this frame, the same for all that starts or moves in it.
    private(set) var time = 0.0

    private var moving: [UInt64: ViewNode] = [:]
    private var passing: [UInt64: ViewNode] = [:]
    private var waiting: [UInt64: (node: ViewNode, earliest: Double)] = [:]
    private var loop: Task<Void, Never>?
    /// Whether the backend shows the frames, and has shown one since the loop looked last.
    private var followsDisplay = false, hasShown = false
    /// How often the loop looks whether the display has frames.
    var patience: Duration = .milliseconds(100)

    init(reconciler: Reconciler) { self.reconciler = reconciler }

    var isRunning: Bool { !moving.isEmpty || !passing.isEmpty || !waiting.isEmpty }

    func beginUpdate() { time = clock() }

    /// Whether `node` has asked for a frame that hasn't come yet.
    func isWaiting(_ node: ViewNode) -> Bool { waiting[node.nodeID] != nil }

    /// Updates `node` again at the next frame, or at the first one after `interval`.
    func requestFrame(for node: ViewNode, after interval: Double = 0) {
        // Frames come a little early or late.
        waiting[node.nodeID] = (node, interval > 0 ? time + interval - 0.004 : 0)
        runIfNeeded()
    }

    func forget(_ node: ViewNode) {
        moving.removeValue(forKey: node.nodeID)
        passing.removeValue(forKey: node.nodeID)
        waiting.removeValue(forKey: node.nodeID)
        node.motion = nil
        node.passage = nil
        node.dataMotion = nil
    }

    // MARK: Widgets

    /// What to show of a widget that should change from `old` to `new`.
    func shown(on node: ViewNode, from old: WidgetDescriptor, to new: WidgetDescriptor) -> WidgetDescriptor {
        passing(node, changed(on: node, from: old, to: new))
    }

    private func changed(on node: ViewNode, from old: WidgetDescriptor, to new: WidgetDescriptor) -> WidgetDescriptor {
        let animation = reconciler.transaction.disablesAnimations ? nil : reconciler.transaction.animation
        guard animation != nil || node.motion != nil, old.kind == new.kind else {
            stop(node)
            return new
        }
        return moved(on: node, from: old, to: new, with: animation)
    }

    /// Apart from `changed`, as it takes much more of the stack, and most changes aren't animated.
    private func moved(on node: ViewNode, from old: WidgetDescriptor, to new: WidgetDescriptor, with animation: Animation?) -> WidgetDescriptor {
        let before = node.motion?.shown ?? old.properties
        var tracks = node.motion?.tracks ?? []
        for field in AnimatedField.all(for: new.kind) where !field.isSame(old.properties.values, new.properties.values) {
            let interrupted = tracks.first { $0.field === field }
            tracks.removeAll { $0.field === field }
            var probe = new.properties.values
            if let interrupted, let merged = animation?.merged(with: interrupted.animation, at: time - interrupted.start),
               field.blend(interrupted.from.values, new.properties.values, 0, &probe) {
                tracks.append(WidgetMotion.Track(field: field, from: interrupted.from, animation: merged, start: interrupted.start))
                continue
            }
            if let animation, field.blend(before.values, new.properties.values, 0, &probe) {
                var track = WidgetMotion.Track(field: field, from: before, animation: animation.started, start: time)
                if let interrupted, let read = field.read, let from = read(before.values), let to = read(new.properties.values), to != from,
                   let oldFrom = read(interrupted.from.values), let oldTo = read(old.properties.values) {
                    let speed = interrupted.animation.speed(at: time - interrupted.start, speed: interrupted.speed)
                    track.speed = speed * (oldTo - oldFrom) / (to - from)
                }
                tracks.append(track)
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

    /// The next change of `node` begins with this look.
    func resume(_ node: ViewNode, from look: WidgetDescriptor) {
        guard let now = node.lastDescriptor, now.kind == look.kind else { return }
        node.motion = WidgetMotion(tracks: [], shown: look.properties)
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
            guard let progress = track.progress(at: time) else { return true }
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

    // MARK: Transitions

    func start(_ passage: Passage, of node: ViewNode) {
        node.passage = passage
        passing[node.nodeID] = node
        runIfNeeded()
    }

    /// Shows a widget that isn't updated otherwise as it is now.
    func show(_ node: ViewNode) {
        guard let handle = node.widgetHandle, let target = node.lastDescriptor else { return }
        reconciler.backend.updateWidget(handle, descriptor: passing(node, advance(node, to: target)))
    }

    /// `descriptor` as it looks on its way in or out.
    func passing(_ node: ViewNode, _ descriptor: WidgetDescriptor) -> WidgetDescriptor {
        guard let passage = node.passage else { return descriptor }
        var values = descriptor.properties.values
        passage.effect.apply(passage.amount(at: time) ?? (passage.leaving == nil ? 0 : 1), to: &values)
        values.animationName = nil
        if let view = passage.leaving {
            values.allowsHitTesting = false
            values.collapses = view.collapses
        }
        return WidgetDescriptor(kind: descriptor.kind, properties: WidgetProperties(values))
    }

    /// Ends the transition if it is over. Returns the removed view that has left with it, if one has.
    private func finishPassage(of node: ViewNode) -> LeavingView? {
        guard let passage = node.passage, passage.amount(at: time) == nil else { return nil }
        passing.removeValue(forKey: node.nodeID)
        guard let view = passage.leaving else {
            node.passage = nil
            return nil
        }
        // It stays out until the others that leave with it are.
        view.remaining -= 1
        return view.remaining == 0 ? view : nil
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
            let transaction = reconciler.transaction
            motion.change(to: target, with: transaction.disablesAnimations ? nil : transaction.animation, at: time)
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
        let backend = reconciler.backend
        if backend.wantsFrames({ [weak self] in self?.showDisplayFrame() }) {
            return followDisplay(of: backend)
        }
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

    /// The display has no frames for a window that is minimized, for example. What moves gets to its
    /// end in that one too.
    private func followDisplay(of backend: any DesktopBackend) {
        (followsDisplay, hasShown) = (true, false)
        loop = Task { @MainActor [weak self, patience] in
            while true {
                try? await Task.sleep(for: patience)
                guard let self else {
                    _ = backend.wantsFrames(nil)
                    return
                }
                if Task.isCancelled { return }
                self.lookForFrames()
                guard self.followsDisplay else { return }
            }
        }
    }

    /// Shows a frame if the display has had none since the last time.
    func lookForFrames() {
        if !hasShown { showFrame() }
        hasShown = false
        if !isRunning { leaveDisplay() }
    }

    private func showDisplayFrame() {
        // One more can be on its way.
        guard followsDisplay else { return }
        hasShown = true
        showFrame()
        if !isRunning { leaveDisplay() }
    }

    /// Nothing moves any more, or nobody sees it.
    func leaveDisplay() {
        guard followsDisplay else { return }
        followsDisplay = false
        loop?.cancel()
        loop = nil
        _ = reconciler.backend.wantsFrames(nil)
    }

    func showFrame() {
        reconciler.backend.scheduleFlush { [weak self] in
            guard let self else { return }
            self.time = self.clock()
            var gone: [LeavingView] = []
            for node in Array(self.moving.merging(self.passing) { node, _ in node }.values) {
                guard node.widgetHandle != nil, node.lastDescriptor != nil else {
                    self.stop(node)
                    self.passing.removeValue(forKey: node.nodeID)
                    continue
                }
                if let view = self.finishPassage(of: node) { gone.append(view) }
                self.show(node)
            }
            for view in gone { self.reconciler.finishLeaving(view) }
            let nodes = self.waiting.values.filter { $0.earliest <= self.time }.map(\.node)
            for node in nodes { self.waiting[node.nodeID] = nil }
            self.reconciler.update(nodes)
        }
    }
}
