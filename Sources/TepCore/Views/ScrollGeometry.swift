// onScrollGeometryChange, from the sizes and positions that hosts report for any view.

import Foundation

private struct ScrollGeometrySinksKey: EnvironmentKey {
    static var defaultValue: [@MainActor (ScrollGeometry) -> Void] { [] }
}

extension EnvironmentValues {
    /// Who wants to know where the next `ScrollView` inside is scrolled to.
    var scrollGeometrySinks: [@MainActor (ScrollGeometry) -> Void] {
        get { self[ScrollGeometrySinksKey.self] }
        set { self[ScrollGeometrySinksKey.self] = newValue }
    }
}

/// The place and size of a `ScrollView`, for the views in it. Its host reports them once one asks.
@MainActor
final class _ScrollContainer {
    /// The nearest scroll view, among the coordinate spaces.
    nonisolated static let space = "tepui.scrollView"

    let source = PositionSource()
    let isHorizontal: Bool
    private(set) var isUsed = false
    var onFirstUse: (@MainActor () -> Void)?
    var size: CGSize? {
        didSet {
            source.size = size
            if size != oldValue { source.notifyReaders() }
        }
    }

    init(isHorizontal: Bool) {
        self.isHorizontal = isHorizontal
        source.onSizeUse = { [weak self] in self?.use() }
    }

    func use() {
        guard !isUsed else { return }
        isUsed = true
        onFirstUse?()
    }

    /// How much of a view with this frame is hidden before (-1...0) or after (0...1) the visible part.
    nonisolated static func hiddenPart(of frame: CGRect, in size: CGSize, isHorizontal: Bool) -> Double {
        let (start, length, room) = isHorizontal ? (frame.minX, frame.width, size.width) : (frame.minY, frame.height, size.height)
        guard length > 0 else { return 0 }
        if start < 0 { return max(-1, Double(start / length)) }
        return min(1, max(0, Double((start + length - room) / length)))
    }
}

private struct ScrollContainerKey: EnvironmentKey {
    static var defaultValue: _ScrollContainer? { nil }
}

extension EnvironmentValues {
    var scrollContainer: _ScrollContainer? {
        get { self[ScrollContainerKey.self] }
        set { self[ScrollContainerKey.self] = newValue }
    }
}

private struct ScrollVisibilityView<Content: View>: View {
    let content: Content
    let threshold: Double
    let action: @MainActor (Bool) -> Void
    @Environment(\.scrollContainer) private var container

    @MainActor
    private final class Last { var isVisible = false }

    @State private var last = Last()

    var body: some View {
        let container = container, threshold = threshold, last = last, action = action
        container?.use()
        return content.onGeometryChange(for: Bool.self, of: { proxy in
            let frame = proxy.frame(in: .named(_ScrollContainer.space))
            return MainActor.assumeIsolated {
                guard let container, let size = container.size else { return false }
                return 1 - abs(_ScrollContainer.hiddenPart(of: frame, in: size, isHorizontal: container.isHorizontal)) >= max(threshold, 1e-6)
            }
        }) { isVisible in
            guard last.isVisible != isVisible else { return }
            last.isVisible = isVisible
            action(isVisible)
        }
    }
}

public extension View {
    /// Calls `action` as at least `threshold` of this view scrolls into the `ScrollView` around it, and out.
    func onScrollVisibilityChange(threshold: Double = 0.5, _ action: @escaping @MainActor (Bool) -> Void) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ScrollVisibilityView(content: self, threshold: threshold, action: action)
    }
}

/// A `ScrollView` that tells `sinks` about its geometry.
struct _TrackedScrollView<Content: View>: View {
    let scrollView: ScrollView<Content>
    let sinks: [@MainActor (ScrollGeometry) -> Void]

    @MainActor
    private final class Tracker {
        let space = UUID()
        var content: CGRect?
        var container: CGSize?
    }

    @State private var tracker = Tracker()

    var body: some View {
        let tracker = tracker, space = tracker.space
        ScrollView<GeometryChangeModifierView<Content, CGRect>>(scrollView.axes, showsIndicators: scrollView.showsIndicators) {
            GeometryChangeModifierView(content: scrollView.content, transform: { $0.frame(in: .named(space)) }) { _, frame in
                tracker.content = frame
                report()
            }
        }
        .onGeometryChange(for: CGSize.self, of: { $0.size }) { size in
            tracker.container = size
            report()
        }
        .coordinateSpace(name: space)
    }

    private func report() {
        guard let content = tracker.content, let container = tracker.container else { return }
        let geometry = ScrollGeometry(
            contentOffset: CGPoint(x: -content.minX, y: -content.minY), contentSize: content.size, containerSize: container
        )
        for sink in sinks { sink(geometry) }
    }
}

/// What a scroll view is doing.
public enum ScrollPhase: String, Hashable, Sendable, CustomDebugStringConvertible {
    case idle, tracking, interacting, decelerating, animating

    public var isScrolling: Bool { self != .idle }
    public var debugDescription: String { rawValue }
}

public struct ScrollPhaseChangeContext {
    public let geometry: ScrollGeometry
    /// In points per second. Nil when the scroll view stands still.
    public let velocity: CGVector?
}

private struct ScrollPhaseChangeView<Content: View>: View {
    let content: Content
    let action: @MainActor (ScrollPhase, ScrollPhase, ScrollPhaseChangeContext) -> Void

    @MainActor
    private final class Last {
        var geometry: ScrollGeometry?
        var time = Date.distantPast
        var phase = ScrollPhase.idle
        var stop: Task<Void, Never>?
        deinit { stop?.cancel() }
    }

    @State private var last = Last()

    var body: some View {
        let last = last, action = action
        content.transformEnvironment(\.scrollGeometrySinks) { sinks in
            sinks.append { geometry in
                let old = last.geometry, now = Date(), seconds = now.timeIntervalSince(last.time)
                last.geometry = geometry
                last.time = now
                // A size that changes can move the content too, but nobody scrolls then.
                guard let old, old.contentOffset != geometry.contentOffset, old.contentSize == geometry.contentSize,
                      old.containerSize == geometry.containerSize else { return }
                if last.phase == .idle {
                    last.phase = .interacting
                    let isRecent = seconds > 0 && seconds < 0.1
                    let velocity = isRecent ? CGVector(
                        dx: (geometry.contentOffset.x - old.contentOffset.x) / seconds,
                        dy: (geometry.contentOffset.y - old.contentOffset.y) / seconds
                    ) : nil
                    action(.idle, .interacting, ScrollPhaseChangeContext(geometry: geometry, velocity: velocity))
                }
                last.stop?.cancel()
                last.stop = Task { @MainActor [weak last] in
                    try? await Task.sleep(for: .milliseconds(150))
                    guard !Task.isCancelled, let last, last.phase != .idle, let geometry = last.geometry else { return }
                    let phase = last.phase
                    last.phase = .idle
                    action(phase, .idle, ScrollPhaseChangeContext(geometry: geometry, velocity: nil))
                }
            }
        }
    }
}

public extension View {
    /// Calls `action` as the first `ScrollView` in this view begins to scroll, and once it stands still.
    /// While it scrolls the phase is always `.interacting`: hosts don't tell who or what scrolls.
    func onScrollPhaseChange(_ action: @escaping @MainActor (_ oldPhase: ScrollPhase, _ newPhase: ScrollPhase) -> Void) -> some View {
        onScrollPhaseChange { old, new, _ in action(old, new) }
    }

    func onScrollPhaseChange(
        _ action: @escaping @MainActor (_ oldPhase: ScrollPhase, _ newPhase: ScrollPhase, _ context: ScrollPhaseChangeContext) -> Void
    ) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ScrollPhaseChangeView(content: self, action: action)
    }
}

private struct ScrollGeometryChangeView<Content: View, Value: Equatable>: View {
    let content: Content
    let transform: (ScrollGeometry) -> Value
    let action: @MainActor (Value, Value) -> Void

    @MainActor
    private final class Last { var value: Value? }

    @State private var last = Last()

    var body: some View {
        let last = last, transform = transform, action = action
        content.transformEnvironment(\.scrollGeometrySinks) { sinks in
            sinks.append { geometry in
                let value = transform(geometry), old = last.value
                guard old != value else { return }
                last.value = value
                action(old ?? value, value)
            }
        }
    }
}

public extension View {
    /// Follows the first `ScrollView` in this view. A `List` doesn't tell where it is scrolled to.
    func onScrollGeometryChange<T: Equatable>(
        for type: T.Type,
        of transform: @escaping (ScrollGeometry) -> T,
        action: @escaping @MainActor (_ oldValue: T, _ newValue: T) -> Void
    ) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ScrollGeometryChangeView(content: self, transform: transform, action: action)
    }
}
