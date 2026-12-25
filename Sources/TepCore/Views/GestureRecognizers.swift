import Foundation

// `UIGestureRecognizerRepresentable` and `NSGestureRecognizerRepresentable`: recognizers that get their touches
// from TepUI's own gestures. Without the Objective-C runtime there are no targets and selectors, so a
// representable hears of them in its `handle…Action`, as it does in SwiftUI.

/// A gesture that also tells of touches that come to nothing.
private struct _ObservedGesture<Base: Gesture>: Gesture, _Recognizer {
    typealias Body = Never
    typealias Value = Base.Value
    let base: Base
    let observe: @MainActor (_GesturePhase<Base.Value>) -> Void

    var leaves: [_GestureLeaf] { base.allLeaves }

    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? {
        let phase = base.recognize(input, memory)
        if let phase { observe(phase) }
        return phase
    }
}

/// What the recognizers of UIKit and AppKit have in common.
@MainActor @preconcurrency
open class TepGestureRecognizer {
    public enum State: Int, Sendable {
        case possible, began, changed, ended, cancelled, failed
        nonisolated public static let recognized = State.ended
    }

    open var state = State.possible
    open var isEnabled = true
    open var name: String?
    /// Where the fingers or the pointer are in the view, how far they went, and how fast.
    fileprivate var point: CGPoint?
    fileprivate var moved: CGPoint?
    fileprivate var speed: CGPoint?
    fileprivate var start = CGPoint.zero
    fileprivate var place: _RecognizerPlace?
    fileprivate var action: (() -> Void)?
    private var lastTime = 0.0
    private var isRefused = false

    public init() {}

    fileprivate var mayBegin: Bool { true }
    /// The view with the gesture that this recognizes.
    fileprivate func attached(to content: AnyView) -> AnyView { content }

    fileprivate func attach<G: Gesture>(_ gesture: G, to content: AnyView, isDiscrete: Bool = false, _ read: @escaping @MainActor (G.Value) -> Void) -> AnyView {
        AnyView(content.gesture(_ObservedGesture(base: gesture) { [weak self] phase in
            guard let self else { return }
            switch phase {
            case .possible: break
            case .changed(let value): if !isDiscrete { self.move(to: .changed) { read(value) } }
            case .ended(let value): self.move(to: .ended) { read(value) }
            case .failed: self.move(to: .cancelled) {}
            }
        }, isEnabled: isEnabled))
    }

    private func move(to new: State, _ read: () -> Void) {
        let hadBegun = state == .began || state == .changed
        if new == .cancelled, !hadBegun {
            isRefused = false
            return
        }
        if !hadBegun, !isRefused {
            read()
            isRefused = !mayBegin
        }
        guard !isRefused else {
            if new != .changed { isRefused = false }
            return
        }
        read()
        state = new == .changed && !hadBegun ? .began : new
        action?()
        guard new != .changed else { return }
        state = .possible
    }

    /// A drag: what the hosts say of it, and the speed from that.
    fileprivate func read(_ drag: DragGesture.Value) {
        let now = ProcessInfo.processInfo.systemUptime
        if state == .possible {
            (start, speed, lastTime) = (drag.startLocation, .zero, now)
        } else if let point, now > lastTime, drag.location != point {
            let time = now - lastTime
            speed = CGPoint(x: (drag.location.x - point.x) / time, y: (drag.location.y - point.y) / time)
            lastTime = now
        }
        point = drag.location
        moved = CGPoint(x: drag.location.x - start.x, y: drag.location.y - start.y)
    }
}

/// Where the view of a recognizer is.
@MainActor
final class _RecognizerPlace {
    var proxy: GeometryProxy?
    weak var recognizer: TepGestureRecognizer?

    func origin(in space: CoordinateSpace) -> CGPoint { proxy?.frame(in: space).origin ?? .zero }
}

/// A recognizer and its coordinator, for as long as the view is there.
@MainActor
private final class _RecognizerStorage {
    let place = _RecognizerPlace()
    var coordinator: Any?
    var recognizer: TepGestureRecognizer?
}

private struct _RecognizedView<Content: View>: View {
    let content: Content
    /// Makes the recognizer or updates the one there is.
    let prepare: @MainActor (_RecognizerStorage) -> TepGestureRecognizer
    @State private var storage = _RecognizerStorage()

    init(content: Content, prepare: @escaping @MainActor (_RecognizerStorage) -> TepGestureRecognizer) {
        (self.content, self.prepare) = (content, prepare)
    }

    var body: some View {
        let place = storage.place, recognizer = prepare(storage)
        recognizer.attached(to: AnyView(content))
            .onGeometryChange(for: CGRect.self) { proxy in
                MainActor.assumeIsolated { place.proxy = proxy }
                return proxy.frame(in: .global)
            } action: { _ in }
    }
}

#if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))

@MainActor @preconcurrency
open class UIGestureRecognizer: TepGestureRecognizer {
    public override init() { super.init() }
    open weak var delegate: (any UIGestureRecognizerDelegate)?
    fileprivate override var mayBegin: Bool { delegate?.gestureRecognizerShouldBegin(self) ?? true }

    /// In `view`, which stands for the SwiftUI view with the gesture, or in the window for nil.
    open func location(in view: UIView?) -> CGPoint {
        let origin = view == nil ? place?.origin(in: .global) ?? .zero : .zero
        return CGPoint(x: (point?.x ?? 0) + origin.x, y: (point?.y ?? 0) + origin.y)
    }
}

/// Gestures of views inside each other are told apart as in SwiftUI, so only `gestureRecognizerShouldBegin` is asked.
@MainActor @preconcurrency
public protocol UIGestureRecognizerDelegate: AnyObject {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool
}

public extension UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool { true }
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}

@MainActor @preconcurrency
open class UITapGestureRecognizer: UIGestureRecognizer {
    public override init() { super.init() }
    open var numberOfTapsRequired = 1

    fileprivate override func attached(to content: AnyView) -> AnyView {
        attach(SpatialTapGesture(count: numberOfTapsRequired), to: content, isDiscrete: true) { [weak self] in self?.point = $0.location }
    }
}

@MainActor @preconcurrency
open class UIPanGestureRecognizer: UIGestureRecognizer {
    public override init() { super.init() }

    fileprivate override func attached(to content: AnyView) -> AnyView {
        attach(DragGesture(), to: content) { [weak self] in self?.read($0) }
    }

    open func translation(in view: UIView?) -> CGPoint { moved ?? .zero }
    open func velocity(in view: UIView?) -> CGPoint { speed ?? .zero }

    open func setTranslation(_ translation: CGPoint, in view: UIView?) {
        let location = point ?? .zero
        start = CGPoint(x: location.x - translation.x, y: location.y - translation.y)
        moved = translation
    }
}

@MainActor @preconcurrency
open class UILongPressGestureRecognizer: UIGestureRecognizer {
    public override init() { super.init() }
    open var minimumPressDuration: TimeInterval = 0.5
    open var allowableMovement: CGFloat = 10

    fileprivate override func attached(to content: AnyView) -> AnyView {
        attach(_HoldGesture(minimumDuration: minimumPressDuration), to: content) { [weak self] in self?.read($0) }
    }
}

@MainActor @preconcurrency
open class UIPinchGestureRecognizer: UIGestureRecognizer {
    public override init() { super.init() }
    private var last: CGFloat = 1
    private var base: CGFloat = 1
    /// An app can set it to count from there.
    open var scale: CGFloat {
        get { last / base }
        set { base = newValue == 0 ? last : last / newValue }
    }
    open private(set) var velocity: CGFloat = 0

    fileprivate override func attached(to content: AnyView) -> AnyView {
        attach(MagnifyGesture(), to: content) { [weak self] value in
            guard let self else { return }
            if self.state == .possible { self.base = 1 }
            self.last = value.magnification
            self.velocity = value.velocity
            self.point = value.startLocation
        }
    }
}

@MainActor @preconcurrency
open class UIRotationGestureRecognizer: UIGestureRecognizer {
    public override init() { super.init() }
    private var last = 0.0
    private var base = 0.0
    /// In radians. An app can set it to count from there.
    open var rotation: CGFloat {
        get { (last - base) }
        set { base = last - newValue }
    }
    open private(set) var velocity: CGFloat = 0

    fileprivate override func attached(to content: AnyView) -> AnyView {
        attach(RotateGesture(), to: content) { [weak self] value in
            guard let self else { return }
            if self.state == .possible { self.base = 0 }
            self.last = value.rotation.radians
            self.velocity = value.velocity.radians
            self.point = value.startLocation
        }
    }
}

@MainActor
public struct UIGestureRecognizerRepresentableCoordinateSpaceConverter {
    fileprivate let place: _RecognizerPlace

    private func shifted(_ point: CGPoint, by origin: CGPoint) -> CGPoint { CGPoint(x: point.x + origin.x, y: point.y + origin.y) }

    public func convert(globalPoint: CGPoint, to coordinateSpace: some CoordinateSpaceProtocol = .local) -> CGPoint {
        let global = place.origin(in: .global), origin = place.origin(in: coordinateSpace.coordinateSpace)
        return shifted(globalPoint, by: CGPoint(x: origin.x - global.x, y: origin.y - global.y))
    }

    public var localLocation: CGPoint { location(in: .local) }
    public func location(in coordinateSpace: some CoordinateSpaceProtocol) -> CGPoint {
        shifted(place.recognizer?.point ?? .zero, by: place.origin(in: coordinateSpace.coordinateSpace))
    }

    /// Nil for a recognizer that has none, such as a tap. Spaces are only moved here, never turned or scaled.
    public var localVelocity: CGPoint? { velocity(in: .local) }
    public func velocity(in coordinateSpace: some CoordinateSpaceProtocol) -> CGPoint? { place.recognizer?.speed }
    public var localTranslation: CGPoint? { translation(in: .local) }
    public func translation(in coordinateSpace: some CoordinateSpaceProtocol) -> CGPoint? { place.recognizer?.moved }
}

@MainActor
public struct UIGestureRecognizerRepresentableContext<Representable: UIGestureRecognizerRepresentable> {
    public let coordinator: Representable.Coordinator
    public let converter: UIGestureRecognizerRepresentableCoordinateSpaceConverter
}

/// Taps, pans, long presses, pinches and rotations work. A recognizer of the app's own gets no touches.
@MainActor @preconcurrency
public protocol UIGestureRecognizerRepresentable {
    associatedtype UIGestureRecognizerType: UIGestureRecognizer
    associatedtype Coordinator = Void
    typealias Context = UIGestureRecognizerRepresentableContext<Self>
    typealias CoordinateSpaceConverter = UIGestureRecognizerRepresentableCoordinateSpaceConverter

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator
    func makeUIGestureRecognizer(context: Context) -> UIGestureRecognizerType
    func updateUIGestureRecognizer(_ recognizer: UIGestureRecognizerType, context: Context)
    func handleUIGestureRecognizerAction(_ recognizer: UIGestureRecognizerType, context: Context)
}

public extension UIGestureRecognizerRepresentable {
    func updateUIGestureRecognizer(_ recognizer: UIGestureRecognizerType, context: Context) {}
    func handleUIGestureRecognizerAction(_ recognizer: UIGestureRecognizerType, context: Context) {}
}

public extension UIGestureRecognizerRepresentable where Coordinator == Void {
    func makeCoordinator(converter: CoordinateSpaceConverter) {}
}

public extension View {
    func gesture<R: UIGestureRecognizerRepresentable>(_ representable: R) -> some View {
        _RecognizedView(content: self) { storage in
            let converter = R.CoordinateSpaceConverter(place: storage.place)
            let coordinator = storage.coordinator as? R.Coordinator ?? representable.makeCoordinator(converter: converter)
            storage.coordinator = coordinator
            let context = R.Context(coordinator: coordinator, converter: converter)
            let recognizer = storage.recognizer as? R.UIGestureRecognizerType ?? representable.makeUIGestureRecognizer(context: context)
            storage.recognizer = recognizer
            storage.place.recognizer = recognizer
            recognizer.place = storage.place
            representable.updateUIGestureRecognizer(recognizer, context: context)
            recognizer.action = { [weak recognizer] in
                if let recognizer { representable.handleUIGestureRecognizerAction(recognizer, context: context) }
            }
            return recognizer
        }
    }
}
#endif

#if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))

@MainActor @preconcurrency
open class NSGestureRecognizer: TepGestureRecognizer {
    public override init() { super.init() }
    open weak var delegate: (any NSGestureRecognizerDelegate)?
    fileprivate override var mayBegin: Bool { delegate?.gestureRecognizerShouldBegin(self) ?? true }

    /// In `view`, which stands for the SwiftUI view with the gesture, or in the window for nil.
    open func location(in view: NSView?) -> CGPoint {
        let origin = view == nil ? place?.origin(in: .global) ?? .zero : .zero
        return CGPoint(x: (point?.x ?? 0) + origin.x, y: (point?.y ?? 0) + origin.y)
    }
}

/// Gestures of views inside each other are told apart as in SwiftUI, so only `gestureRecognizerShouldBegin` is asked.
@MainActor @preconcurrency
public protocol NSGestureRecognizerDelegate: AnyObject {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: NSGestureRecognizer) -> Bool
    func gestureRecognizer(_ gestureRecognizer: NSGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: NSGestureRecognizer) -> Bool
}

public extension NSGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: NSGestureRecognizer) -> Bool { true }
    func gestureRecognizer(_ gestureRecognizer: NSGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: NSGestureRecognizer) -> Bool { false }
}

@MainActor @preconcurrency
open class NSClickGestureRecognizer: NSGestureRecognizer {
    public override init() { super.init() }
    open var numberOfClicksRequired = 1

    fileprivate override func attached(to content: AnyView) -> AnyView {
        attach(SpatialTapGesture(count: numberOfClicksRequired), to: content, isDiscrete: true) { [weak self] in self?.point = $0.location }
    }
}

@MainActor @preconcurrency
open class NSPanGestureRecognizer: NSGestureRecognizer {
    public override init() { super.init() }

    fileprivate override func attached(to content: AnyView) -> AnyView {
        attach(DragGesture(), to: content) { [weak self] in self?.read($0) }
    }

    open func translation(in view: NSView?) -> CGPoint { moved ?? .zero }
    open func velocity(in view: NSView?) -> CGPoint { speed ?? .zero }

    open func setTranslation(_ translation: CGPoint, in view: NSView?) {
        let location = point ?? .zero
        start = CGPoint(x: location.x - translation.x, y: location.y - translation.y)
        moved = translation
    }
}

@MainActor @preconcurrency
open class NSPressGestureRecognizer: NSGestureRecognizer {
    public override init() { super.init() }
    open var minimumPressDuration: TimeInterval = 0.5
    open var allowableMovement: CGFloat = 10

    fileprivate override func attached(to content: AnyView) -> AnyView {
        attach(_HoldGesture(minimumDuration: minimumPressDuration), to: content) { [weak self] in self?.read($0) }
    }
}

@MainActor @preconcurrency
open class NSMagnificationGestureRecognizer: NSGestureRecognizer {
    public override init() { super.init() }
    private var last: CGFloat = 1
    private var base: CGFloat = 0
    /// How much larger: 0 is for no change. An app can set it to count from there.
    open var magnification: CGFloat {
        get { last - 1 - base }
        set { base = last - 1 - newValue }
    }

    fileprivate override func attached(to content: AnyView) -> AnyView {
        attach(MagnifyGesture(), to: content) { [weak self] value in
            guard let self else { return }
            if self.state == .possible { self.base = 0 }
            self.last = value.magnification
            self.point = value.startLocation
        }
    }
}

@MainActor @preconcurrency
open class NSRotationGestureRecognizer: NSGestureRecognizer {
    public override init() { super.init() }
    private var last = 0.0
    private var base = 0.0
    /// In radians, counterclockwise as in AppKit. An app can set it to count from there.
    open var rotation: CGFloat {
        get { -(last - base) }
        set { base = last + newValue }
    }
    open var rotationInDegrees: CGFloat {
        get { rotation * 180 / .pi }
        set { rotation = newValue * .pi / 180 }
    }

    fileprivate override func attached(to content: AnyView) -> AnyView {
        attach(RotateGesture(), to: content) { [weak self] value in
            guard let self else { return }
            if self.state == .possible { self.base = 0 }
            self.last = value.rotation.radians
            self.point = value.startLocation
        }
    }
}

@MainActor
public struct NSGestureRecognizerRepresentableCoordinateSpaceConverter {
    fileprivate let place: _RecognizerPlace

    private func shifted(_ point: CGPoint, by origin: CGPoint) -> CGPoint { CGPoint(x: point.x + origin.x, y: point.y + origin.y) }

    public func convert(globalPoint: CGPoint, to coordinateSpace: some CoordinateSpaceProtocol = .local) -> CGPoint {
        let global = place.origin(in: .global), origin = place.origin(in: coordinateSpace.coordinateSpace)
        return shifted(globalPoint, by: CGPoint(x: origin.x - global.x, y: origin.y - global.y))
    }

    public var localLocation: CGPoint { location(in: .local) }
    public func location(in coordinateSpace: some CoordinateSpaceProtocol) -> CGPoint {
        shifted(place.recognizer?.point ?? .zero, by: place.origin(in: coordinateSpace.coordinateSpace))
    }

    /// Nil for a recognizer that has none, such as a tap. Spaces are only moved here, never turned or scaled.
    public var localVelocity: CGPoint? { velocity(in: .local) }
    public func velocity(in coordinateSpace: some CoordinateSpaceProtocol) -> CGPoint? { place.recognizer?.speed }
    public var localTranslation: CGPoint? { translation(in: .local) }
    public func translation(in coordinateSpace: some CoordinateSpaceProtocol) -> CGPoint? { place.recognizer?.moved }
}

@MainActor
public struct NSGestureRecognizerRepresentableContext<Representable: NSGestureRecognizerRepresentable> {
    public let coordinator: Representable.Coordinator
    public let converter: NSGestureRecognizerRepresentableCoordinateSpaceConverter
}

/// Taps, pans, long presses, pinches and rotations work. A recognizer of the app's own gets no touches.
@MainActor @preconcurrency
public protocol NSGestureRecognizerRepresentable {
    associatedtype NSGestureRecognizerType: NSGestureRecognizer
    associatedtype Coordinator = Void
    typealias Context = NSGestureRecognizerRepresentableContext<Self>
    typealias CoordinateSpaceConverter = NSGestureRecognizerRepresentableCoordinateSpaceConverter

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator
    func makeNSGestureRecognizer(context: Context) -> NSGestureRecognizerType
    func updateNSGestureRecognizer(_ recognizer: NSGestureRecognizerType, context: Context)
    func handleNSGestureRecognizerAction(_ recognizer: NSGestureRecognizerType, context: Context)
}

public extension NSGestureRecognizerRepresentable {
    func updateNSGestureRecognizer(_ recognizer: NSGestureRecognizerType, context: Context) {}
    func handleNSGestureRecognizerAction(_ recognizer: NSGestureRecognizerType, context: Context) {}
}

public extension NSGestureRecognizerRepresentable where Coordinator == Void {
    func makeCoordinator(converter: CoordinateSpaceConverter) {}
}

public extension View {
    func gesture<R: NSGestureRecognizerRepresentable>(_ representable: R) -> some View {
        _RecognizedView(content: self) { storage in
            let converter = R.CoordinateSpaceConverter(place: storage.place)
            let coordinator = storage.coordinator as? R.Coordinator ?? representable.makeCoordinator(converter: converter)
            storage.coordinator = coordinator
            let context = R.Context(coordinator: coordinator, converter: converter)
            let recognizer = storage.recognizer as? R.NSGestureRecognizerType ?? representable.makeNSGestureRecognizer(context: context)
            storage.recognizer = recognizer
            storage.place.recognizer = recognizer
            recognizer.place = storage.place
            representable.updateNSGestureRecognizer(recognizer, context: context)
            recognizer.action = { [weak recognizer] in
                if let recognizer { representable.handleNSGestureRecognizerAction(recognizer, context: context) }
            }
            return recognizer
        }
    }
}
#endif
