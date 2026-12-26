// `Map`, where it looks, and what moves it.

import Foundation
import TepCore

public struct MapCamera: Equatable, Sendable {
    public var centerCoordinate: CLLocationCoordinate2D
    /// In meters.
    public var distance: Double
    public var heading: Double
    public var pitch: Double

    /// Maps are flat, with north up: `heading` and `pitch` are kept, without effect.
    public init(centerCoordinate: CLLocationCoordinate2D, distance: Double, heading: Double = 0, pitch: Double = 0) {
        self.centerCoordinate = centerCoordinate
        self.distance = distance
        self.heading = heading
        self.pitch = pitch
    }

    public static func == (a: MapCamera, b: MapCamera) -> Bool {
        a.centerCoordinate.latitude == b.centerCoordinate.latitude && a.centerCoordinate.longitude == b.centerCoordinate.longitude
            && a.distance == b.distance && a.heading == b.heading && a.pitch == b.pitch
    }
}

public struct MapCameraPosition: Equatable, Sendable {
    indirect enum Kind: Sendable {
        case automatic, camera(MapCamera), region(MKCoordinateRegion), rect(MKMapRect), item(MKMapItem), user(fallback: MapCameraPosition)
    }

    let kind: Kind
    public private(set) var positionedByUser = false

    public static var automatic: Self { Self(kind: .automatic) }
    public static func camera(_ camera: MapCamera) -> Self { Self(kind: .camera(camera)) }
    public static func region(_ region: MKCoordinateRegion) -> Self { Self(kind: .region(region)) }
    public static func rect(_ rect: MKMapRect) -> Self { Self(kind: .rect(rect)) }
    public static func item(_ item: MKMapItem, allowsAutomaticPitch: Bool = true) -> Self { Self(kind: .item(item)) }
    /// Always `fallback`: TepUI doesn't know where the device is.
    public static func userLocation(followsHeading: Bool = false, fallback: MapCameraPosition) -> Self { Self(kind: .user(fallback: fallback)) }

    static func moved(to camera: MapCamera) -> Self { Self(kind: .camera(camera), positionedByUser: true) }

    public var camera: MapCamera? { if case .camera(let camera) = kind, !positionedByUser { camera } else { nil } }
    public var region: MKCoordinateRegion? { if case .region(let region) = kind { region } else { nil } }
    public var rect: MKMapRect? { if case .rect(let rect) = kind { rect } else { nil } }
    public var item: MKMapItem? { if case .item(let item) = kind { item } else { nil } }
    public var fallbackPosition: MapCameraPosition? { if case .user(let fallback) = kind { fallback } else { nil } }
    public var followsUserLocation: Bool { fallbackPosition != nil }
    public var followsUserHeading: Bool { false }
    public var allowsAutomaticPitch: Bool { false }

    public static func == (a: Self, b: Self) -> Bool {
        guard a.positionedByUser == b.positionedByUser else { return false }
        return switch (a.kind, b.kind) {
        case (.automatic, .automatic): true
        case let (.camera(a), .camera(b)): a == b
        case let (.region(a), .region(b)): a.numbers == b.numbers
        case let (.rect(a), .rect(b)): a == b
        case let (.item(a), .item(b)): a == b
        case let (.user(a), .user(b)): a == b
        default: false
        }
    }

    @MainActor func viewport(size: CGSize, entries: () -> [_MapEntry]) -> Viewport {
        switch kind {
        case .camera(let camera): return Viewport(camera, size: size)
        case .region(let region): return Viewport(region, size: size)
        case .rect(let rect): return Viewport(rect, size: size)
        case .item(let item): return Viewport(center: Mercator.point(item.placemark.coordinate), zoom: 15, size: size)
        case .user(let fallback): return fallback.viewport(size: size, entries: entries)
        case .automatic:
            let points = entries().flatMap(\.places).map { MKMapPoint($0) }
            guard let first = points.first else { return Viewport(.world, size: size) }
            let all = points.dropFirst().reduce(MKMapRect(origin: first, size: MKMapSize())) { $0.union(MKMapRect(origin: $1, size: MKMapSize())) }
            // Room for the balloons, and no closer than a few streets.
            var viewport = Viewport(all, size: size, margin: min(60, min(size.width, size.height) / 4))
            viewport.zoom = min(viewport.zoom, 15)
            return viewport
        }
    }
}

public struct MapCameraBounds: Sendable {
    let center: MKMapRect?
    let minimumDistance: Double?
    let maximumDistance: Double?

    public init(minimumDistance: Double? = nil, maximumDistance: Double? = nil) {
        center = nil
        self.minimumDistance = minimumDistance
        self.maximumDistance = maximumDistance
    }
    public init(centerCoordinateBounds: MKMapRect, minimumDistance: Double? = nil, maximumDistance: Double? = nil) {
        center = centerCoordinateBounds
        self.minimumDistance = minimumDistance
        self.maximumDistance = maximumDistance
    }
    public init(centerCoordinateBounds: MKCoordinateRegion, minimumDistance: Double? = nil, maximumDistance: Double? = nil) {
        self.init(
            centerCoordinateBounds: MKMapRect(centerCoordinateBounds), minimumDistance: minimumDistance, maximumDistance: maximumDistance)
    }

    func limit(_ viewport: Viewport) -> Viewport {
        var limited = viewport
        let camera = viewport.camera
        if let minimumDistance, camera.distance < minimumDistance { limited.zoom -= log2(minimumDistance / camera.distance) }
        if let maximumDistance, camera.distance > maximumDistance { limited.zoom += log2(camera.distance / maximumDistance) }
        if let center {
            let world = MKMapSizeWorld.width
            limited.center.x = min(max(limited.center.x, center.minX / world), center.maxX / world)
            limited.center.y = min(max(limited.center.y, center.minY / world), center.maxY / world)
        }
        return limited
    }
}

public struct MapInteractionModes: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let pan = Self(rawValue: 1), zoom = Self(rawValue: 2)
    /// Without effect.
    public static let rotate = Self(rawValue: 4), pitch = Self(rawValue: 8)
    public static let all: Self = [.pan, .zoom, .rotate, .pitch]
}

public enum MapUserTrackingMode: Hashable, Sendable { case none, follow }

public struct MapCameraUpdateContext: Sendable {
    public let camera: MapCamera
    public let region: MKCoordinateRegion
    public let rect: MKMapRect
}

public struct MapCameraUpdateFrequency: Hashable, Sendable {
    let isContinuous: Bool
    public static let onEnd = Self(isContinuous: false), continuous = Self(isContinuous: true)
}

enum MapStart { case none, initial(MapCameraPosition), bound(Binding<MapCameraPosition>), region(Binding<MKCoordinateRegion>) }

struct MapChoice {
    let value: AnyHashable?
    let set: @MainActor (AnyHashable?) -> Void
}

/// A map from the environment's `MapTileSource`.
public struct Map<Content: View>: View {
    private let position: MapStart
    private let bounds: MapCameraBounds?
    private let modes: MapInteractionModes
    private let selection: MapChoice?
    private let content: Content
    private let entries: @MainActor () -> [_MapEntry]

    private init(_ position: MapStart, _ bounds: MapCameraBounds?, _ modes: MapInteractionModes, _ selection: MapChoice?, _ content: Content) where Content == _MapEntries {
        self.position = position
        self.bounds = bounds
        self.modes = modes
        self.selection = selection
        self.content = content
        entries = content.entries
    }

    private static func selection<V: Hashable>(_ binding: Binding<V?>) -> MapChoice {
        MapChoice(value: binding.wrappedValue.map { AnyHashable($0) }) { tag in
            if let tag { if let value = tag.base as? V { binding.wrappedValue = value } } else { binding.wrappedValue = nil }
        }
    }

    public var body: some View {
        GeometryReader { geometry in
            _MapView(
                size: geometry.size, frame: { geometry.frame(in: $0) }, position: position, bounds: bounds, modes: modes, selection: selection,
                entries: entries())
        }
    }

    public init(
        bounds: MapCameraBounds? = nil, interactionModes: MapInteractionModes = .all, scope: Namespace.ID? = nil,
        @MapContentBuilder content: () -> _MapEntries = { _MapEntries() }
    ) where Content == _MapEntries {
        self.init(.none, bounds, interactionModes, nil, content())
    }

    public init(
        initialPosition: MapCameraPosition, bounds: MapCameraBounds? = nil, interactionModes: MapInteractionModes = .all, scope: Namespace.ID? = nil,
        @MapContentBuilder content: () -> _MapEntries = { _MapEntries() }
    ) where Content == _MapEntries {
        self.init(.initial(initialPosition), bounds, interactionModes, nil, content())
    }

    public init(
        position: Binding<MapCameraPosition>, bounds: MapCameraBounds? = nil, interactionModes: MapInteractionModes = .all, scope: Namespace.ID? = nil,
        @MapContentBuilder content: () -> _MapEntries = { _MapEntries() }
    ) where Content == _MapEntries {
        self.init(.bound(position), bounds, interactionModes, nil, content())
    }

    public init<SelectedValue: Hashable>(
        bounds: MapCameraBounds? = nil, interactionModes: MapInteractionModes = .all, selection: Binding<SelectedValue?>, scope: Namespace.ID? = nil,
        @MapContentBuilder content: () -> _MapEntries = { _MapEntries() }
    ) where Content == _MapEntries {
        self.init(.none, bounds, interactionModes, Self.selection(selection), content())
    }

    public init<SelectedValue: Hashable>(
        initialPosition: MapCameraPosition, bounds: MapCameraBounds? = nil, interactionModes: MapInteractionModes = .all,
        selection: Binding<SelectedValue?>, scope: Namespace.ID? = nil, @MapContentBuilder content: () -> _MapEntries = { _MapEntries() }
    ) where Content == _MapEntries {
        self.init(.initial(initialPosition), bounds, interactionModes, Self.selection(selection), content())
    }

    public init<SelectedValue: Hashable>(
        position: Binding<MapCameraPosition>, bounds: MapCameraBounds? = nil, interactionModes: MapInteractionModes = .all,
        selection: Binding<SelectedValue?>, scope: Namespace.ID? = nil, @MapContentBuilder content: () -> _MapEntries = { _MapEntries() }
    ) where Content == _MapEntries {
        self.init(.bound(position), bounds, interactionModes, Self.selection(selection), content())
    }

    public init(
        coordinateRegion: Binding<MKCoordinateRegion>, interactionModes: MapInteractionModes = .all, showsUserLocation: Bool = false,
        userTrackingMode: Binding<MapUserTrackingMode>? = nil
    ) where Content == _MapEntries {
        self.init(.region(coordinateRegion), nil, interactionModes, nil, _MapEntries { [] })
    }

    public init<Items: RandomAccessCollection, Annotation: MapAnnotationProtocol>(
        coordinateRegion: Binding<MKCoordinateRegion>, interactionModes: MapInteractionModes = .all, showsUserLocation: Bool = false,
        userTrackingMode: Binding<MapUserTrackingMode>? = nil, annotationItems: Items,
        annotationContent: @escaping (Items.Element) -> Annotation
    ) where Content == _MapEntries, Items.Element: Identifiable {
        self.init(.region(coordinateRegion), nil, interactionModes, nil, _MapEntries {
            annotationItems.flatMap { annotationContent($0)._mapEntries }
        })
    }
}

private struct _MapView: View {
    let size: CGSize
    let frame: (CoordinateSpace) -> CGRect
    let position: MapStart
    let bounds: MapCameraBounds?
    let modes: MapInteractionModes
    let selection: MapChoice?
    let entries: [_MapEntry]

    /// Where the person moved the map, and the position that this was away from.
    private struct Move: Equatable {
        var viewport: Viewport
        var from: MapCameraPosition
    }

    @State private var move: Move?
    @State private var dragged = CGSize.zero
    @State private var dragStart: CGPoint?
    @State private var pinched = 1.0
    @State private var isMoving = false
    @Environment(\.mapTileSource) private var source
    @Environment(\.mapReference) private var reference
    @Environment(\.mapCameraActions) private var cameraActions
    @Environment(\.mapControls) private var controls
    @Environment(\.mapControlVisibility) private var controlVisibility

    private var asked: MapCameraPosition {
        switch position {
        case .none: .automatic
        case .initial(let position): position
        case .bound(let binding): binding.wrappedValue
        case .region(let binding): .region(binding.wrappedValue)
        }
    }

    @State private var wheelStops: Task<Void, Never>?

    private var zooms: ClosedRange<Double> { 0...Double(source.maximumZoom + 1) }

    private var viewport: Viewport {
        var viewport = if let move, move.from == asked { move.viewport } else { asked.viewport(size: size) { entries } }
        viewport.size = size
        viewport = viewport.limited(to: zooms)
        return bounds?.limit(viewport) ?? viewport
    }

    private func go(to new: Viewport) {
        let new = new.limited(to: zooms)
        move = Move(viewport: bounds?.limit(new) ?? new, from: asked)
    }

    private func settle() {
        isMoving = false
        dragged = .zero
        dragStart = nil
        pinched = 1
        guard let move else { return }
        switch position {
        case .bound(let binding): binding.wrappedValue = .moved(to: move.viewport.camera)
        case .region(let binding): binding.wrappedValue = move.viewport.region
        case .none, .initial: return
        }
        // What it is now, also if the binding is constant.
        self.move?.from = asked
    }

    private func zoom(by levels: Double, at place: CGPoint? = nil) {
        go(to: viewport.zoomed(by: levels, at: place ?? CGPoint(x: size.width / 2, y: size.height / 2), in: zooms))
        settle()
    }

    var body: some View {
        let viewport = viewport
        reference?.viewport = viewport
        reference?.frame = frame
        return Group {
            interactive(ZStack(alignment: .topLeading) {
                Color(red: 0.86, green: 0.87, blue: 0.87).frame(width: size.width, height: size.height)
                MapTileLayer(viewport: viewport, source: source)
                ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                    MapEntryView(
                        entry: entry, viewport: viewport, isSelected: entry.tag != nil && entry.tag == selection?.value,
                        select: selection.flatMap { selection in entry.tag.map { tag in { selection.set(tag) } } })
                }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .clipped())
        }
        .overlay(alignment: .topTrailing) { buttons }
        .overlay(alignment: .bottomTrailing) { MapCredit(source: source) }
        .environment(\.mapControlContext, MapControlContext(viewport: viewport) { zoom(by: $0) })
        .onChange(of: viewport, initial: true) { _, new in tell(new, isContinuous: true) }
        .onChange(of: isMoving ? nil : viewport, initial: true) { _, new in if let new { tell(new, isContinuous: false) } }
    }

    private func tell(_ viewport: Viewport, isContinuous: Bool) {
        let context = MapCameraUpdateContext(camera: viewport.camera, region: viewport.region, rect: viewport.rect)
        for action in cameraActions where action.frequency.isContinuous == isContinuous { action.perform(context) }
    }

    @ViewBuilder private func interactive(_ map: some View) -> some View {
        let taps = Group {
            if selection != nil { map.onTapGesture { selection?.set(nil) } } else { map }
        }
        let zooms = Group {
            if modes.contains(.zoom) {
                taps
                    .gesture(SpatialTapGesture(count: 2).onEnded { zoom(by: 1, at: $0.location) })
                    .simultaneousGesture(MagnifyGesture().onChanged { value in
                        guard value.magnification > 0 else { return }
                        isMoving = true
                        go(to: viewport.zoomed(by: log2(value.magnification / pinched), at: CGPoint(x: size.width / 2, y: size.height / 2), in: self.zooms))
                        pinched = value.magnification
                    }.onEnded { _ in settle() })
                    ._onScrollWheel(at: { turned, place in
                        guard turned.height != 0 else { return }
                        isMoving = true
                        go(to: viewport.zoomed(by: -turned.height / 2, at: place, in: self.zooms))
                        // A wheel doesn't tell when it is let go.
                        wheelStops?.cancel()
                        wheelStops = Task {
                            try? await Task.sleep(for: .milliseconds(250))
                            if !Task.isCancelled { settle() }
                        }
                    })
            } else { taps }
        }
        if modes.contains(.pan) {
            zooms.gesture(DragGesture(minimumDistance: 4).onChanged { value in
                // One that something else took over, such as a scroll view, has no end.
                if dragStart != value.startLocation {
                    dragStart = value.startLocation
                    dragged = .zero
                }
                isMoving = true
                go(to: viewport.moved(by: CGSize(width: value.translation.width - dragged.width, height: value.translation.height - dragged.height)))
                dragged = value.translation
            }.onEnded { _ in settle() })
        } else { zooms }
    }

    private var showsZoomButtons: Bool {
        #if os(Android)
        false // People pinch.
        #else
        modes.contains(.zoom)
        #endif
    }

    @ViewBuilder private var buttons: some View {
        if controlVisibility != .hidden, controls != nil || showsZoomButtons {
            VStack(alignment: .trailing, spacing: 8) {
                if let controls { controls() } else { MapZoomStepper() }
            }
            .padding(8)
        }
    }
}

/// Always there, as the makers of the map ask.
private struct MapCredit: View {
    let source: MapTileSource

    var body: some View {
        Group {
            if let url = source.creditURL { Link(destination: url) { text } } else { text }
        }
        .padding(.horizontal, 4)
        .background(Color.white.opacity(0.75))
    }

    private var text: some View { Text(verbatim: source.credit).font(.caption2).foregroundStyle(Color(red: 0, green: 0.3, blue: 0.6)) }
}

// MARK: Reading a map

@MainActor
final class MapReference {
    var viewport: Viewport?
    var frame: ((CoordinateSpace) -> CGRect)?
}

public struct MapReader<Content: View>: View {
    private let content: (MapProxy) -> Content
    @State private var reference = MapReference()

    public init(@ViewBuilder content: @escaping (MapProxy) -> Content) { self.content = content }
    public var body: some View { content(MapProxy(reference: reference)).environment(\.mapReference, reference) }
}

@MainActor
public struct MapProxy {
    let reference: MapReference

    /// `.local` is the space of the map itself.
    private func origin(in space: some CoordinateSpaceProtocol) -> CGPoint {
        if case .local = space.coordinateSpace { return .zero }
        return reference.frame?(space.coordinateSpace).origin ?? .zero
    }

    public func convert(_ point: CGPoint, from space: some CoordinateSpaceProtocol) -> CLLocationCoordinate2D? {
        let origin = origin(in: space)
        return reference.viewport?.coordinate(at: CGPoint(x: point.x - origin.x, y: point.y - origin.y))
    }

    public func convert(_ coordinate: CLLocationCoordinate2D, to space: some CoordinateSpaceProtocol) -> CGPoint? {
        let origin = origin(in: space)
        return reference.viewport.map { $0.nearestPlace(of: coordinate) }.map { CGPoint(x: $0.x + origin.x, y: $0.y + origin.y) }
    }

    private var size: CGSize { reference.viewport?.size ?? CGSize(width: 400, height: 400) }
    public func camera(framing region: MKCoordinateRegion) -> MapCamera { Viewport(region, size: size).camera }
    public func camera(framing rect: MKMapRect) -> MapCamera { Viewport(rect, size: size).camera }
    public func camera(framing item: MKMapItem, allowPitch: Bool = true) -> MapCamera {
        MapCameraPosition.item(item).viewport(size: size) { [] }.camera
    }
}

// MARK: Controls

struct MapControlContext {
    let viewport: Viewport
    let zoom: @MainActor (Double) -> Void
}

public struct MapZoomStepper: View {
    @Environment(\.mapControlContext) private var context
    public init(scope: Namespace.ID? = nil) {}
    public var body: some View {
        VStack(spacing: 4) {
            Button { context?.zoom(1) } label: { Image(systemName: "plus") }.accessibilityLabel("Zoom in")
            Button { context?.zoom(-1) } label: { Image(systemName: "minus") }.accessibilityLabel("Zoom out")
        }
        .buttonStyle(.bordered)
    }
}

public struct MapScaleView: View {
    @Environment(\.mapControlContext) private var context
    public init(anchorEdge: HorizontalEdge = .leading, scope: Namespace.ID? = nil) {}

    /// The longest round distance that is no wider than 100 points.
    static func distance(metersPerPoint: Double) -> Double {
        let widest = max(metersPerPoint * 100, 1)
        let power = pow(10, log10(widest).rounded(.down))
        return ([5, 2, 1].map { $0 * power }.first { $0 <= widest }) ?? power
    }

    public var body: some View {
        if let viewport = context?.viewport {
            let distance = Self.distance(metersPerPoint: viewport.metersPerPoint)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: distance >= 1000 ? "\(Int(distance / 1000)) km" : "\(Int(distance)) m").font(.caption2).foregroundStyle(Color.black)
                Color.black.frame(width: distance / viewport.metersPerPoint, height: 2)
            }
            .padding(4)
            .background(Color.white.opacity(0.75))
        }
    }
}

/// Nothing, as north is always up.
public struct MapCompass: View {
    public init(scope: Namespace.ID? = nil) {}
    public var body: some View { EmptyView() }
}

/// Nothing, as maps are flat.
public struct MapPitchToggle: View {
    public init(scope: Namespace.ID? = nil) {}
    public var body: some View { EmptyView() }
}

/// Nothing: TepUI doesn't know where the device is.
public struct MapUserLocationButton: View {
    public init(scope: Namespace.ID? = nil) {}
    public var body: some View { EmptyView() }
}

public struct MapStyle: Sendable {
    public enum Elevation: Sendable { case automatic, flat, realistic }
    public enum StandardEmphasis: Sendable { case automatic, muted }

    public static let standard = Self(), imagery = Self(), hybrid = Self()
    public static func standard(
        elevation: Elevation = .automatic, emphasis: StandardEmphasis = .automatic, pointsOfInterest: PointOfInterestCategories = .all,
        showsTraffic: Bool = false
    ) -> Self { Self() }
    public static func imagery(elevation: Elevation = .automatic) -> Self { Self() }
    public static func hybrid(
        elevation: Elevation = .automatic, pointsOfInterest: PointOfInterestCategories = .all, showsTraffic: Bool = false
    ) -> Self { Self() }
}

public extension View {
    /// The server that maps in this view get their pictures from. Not in Apple's MapKit.
    func mapTileSource(_ source: MapTileSource) -> some View { environment(\.mapTileSource, source) }

    /// Without effect: the look of a map is its `mapTileSource`'s.
    func mapStyle(_ value: MapStyle) -> some View { self }

    func mapControls(@ViewBuilder _ content: () -> some View) -> some View {
        let content = AnyView(content())
        return environment(\.mapControls) { content }
    }

    func mapControlVisibility(_ visibility: Visibility) -> some View { environment(\.mapControlVisibility, visibility) }

    /// Without effect: controls are always those of the map they are on.
    func mapScope(_ scope: Namespace.ID) -> some View { self }

    func onMapCameraChange(frequency: MapCameraUpdateFrequency = .onEnd, _ action: @escaping @MainActor () -> Void) -> some View {
        onMapCameraChange(frequency: frequency) { _ in action() }
    }

    func onMapCameraChange(frequency: MapCameraUpdateFrequency = .onEnd, _ action: @escaping @MainActor (MapCameraUpdateContext) -> Void) -> some View {
        transformEnvironment(\.mapCameraActions) { $0.append(MapCameraAction(frequency: frequency, perform: action)) }
    }
}

struct MapCameraAction {
    let frequency: MapCameraUpdateFrequency
    let perform: @MainActor (MapCameraUpdateContext) -> Void
}

private struct MapTileSourceKey: EnvironmentKey { static var defaultValue: MapTileSource { .openStreetMap } }
private struct MapReferenceKey: EnvironmentKey { static var defaultValue: MapReference? { nil } }
private struct MapCameraActionsKey: EnvironmentKey { static var defaultValue: [MapCameraAction] { [] } }
private struct MapControlsKey: EnvironmentKey { static var defaultValue: (@MainActor () -> AnyView)? { nil } }
private struct MapControlVisibilityKey: EnvironmentKey { static var defaultValue: Visibility { .automatic } }
private struct MapControlContextKey: EnvironmentKey { static var defaultValue: MapControlContext? { nil } }

extension EnvironmentValues {
    var mapTileSource: MapTileSource {
        get { self[MapTileSourceKey.self] }
        set { self[MapTileSourceKey.self] = newValue }
    }
    var mapReference: MapReference? {
        get { self[MapReferenceKey.self] }
        set { self[MapReferenceKey.self] = newValue }
    }
    var mapCameraActions: [MapCameraAction] {
        get { self[MapCameraActionsKey.self] }
        set { self[MapCameraActionsKey.self] = newValue }
    }
    var mapControls: (@MainActor () -> AnyView)? {
        get { self[MapControlsKey.self] }
        set { self[MapControlsKey.self] = newValue }
    }
    var mapControlVisibility: Visibility {
        get { self[MapControlVisibilityKey.self] }
        set { self[MapControlVisibilityKey.self] = newValue }
    }
    var mapControlContext: MapControlContext? {
        get { self[MapControlContextKey.self] }
        set { self[MapControlContextKey.self] = newValue }
    }
}
