// What can be on a map: markers, annotations, and shapes.

import Foundation
import TepCore

/// It is a view only so that `ForEach` can hold it.
@MainActor @preconcurrency
public protocol MapContent: View {
    var _mapEntries: [_MapEntry] { get }
}

public extension MapContent {
    var body: some View { EmptyView() }
}

/// One thing on a map.
public struct _MapEntry {
    enum Kind {
        case marker(icon: AnyView?, title: AnyView)
        case annotation(content: AnyView, anchor: UnitPoint, title: AnyView)
        case line([CLLocationCoordinate2D])
        case polygon([CLLocationCoordinate2D])
        case circle(CLLocationCoordinate2D, radius: CLLocationDistance)
    }

    var kind: Kind
    /// Where it is, to fit the map around it.
    var places: [CLLocationCoordinate2D]
    var tag: AnyHashable?
    var tint: AnyShapeStyle?
    var stroke: AnyShapeStyle?
    var strokeStyle: StrokeStyle?
    var hidesTitle = false
}

/// What a `MapContentBuilder` makes.
public struct _MapEntries: MapContent {
    let entries: @MainActor () -> [_MapEntry]
    nonisolated init(entries: @escaping @MainActor () -> [_MapEntry]) { self.entries = entries }
    nonisolated public init() { entries = { [] } }
    public var _mapEntries: [_MapEntry] { entries() }
}

public struct EmptyMapContent: MapContent {
    nonisolated public init() {}
    public var _mapEntries: [_MapEntry] { [] }
}

public struct AnyMapContent: MapContent {
    let base: any MapContent
    public init(_ base: some MapContent) { self.base = base }
    public var _mapEntries: [_MapEntry] { base._mapEntries }
}

@resultBuilder @MainActor
public enum MapContentBuilder {
    public static func buildExpression(_ content: some MapContent) -> _MapEntries { _MapEntries { content._mapEntries } }
    public static func buildBlock(_ parts: _MapEntries...) -> _MapEntries { joined(parts) }
    public static func buildArray(_ parts: [_MapEntries]) -> _MapEntries { joined(parts) }
    public static func buildOptional(_ part: _MapEntries?) -> _MapEntries { part ?? joined([]) }
    public static func buildEither(first part: _MapEntries) -> _MapEntries { part }
    public static func buildEither(second part: _MapEntries) -> _MapEntries { part }
    public static func buildLimitedAvailability(_ part: _MapEntries) -> _MapEntries { part }
    private static func joined(_ parts: [_MapEntries]) -> _MapEntries { _MapEntries { parts.flatMap { $0._mapEntries } } }
}

extension ForEach: MapContent where Content: MapContent {
    public var _mapEntries: [_MapEntry] { data.flatMap { content($0)._mapEntries } }
}

/// For more than one thing, or an `if`, in a `ForEach` on a map.
public extension ForEach where Content == _MapEntries {
    @_disfavoredOverload
    init(_ data: Data, id: KeyPath<Data.Element, ID>, @MapContentBuilder content: @escaping @MainActor (Data.Element) -> _MapEntries) {
        let make = content
        self.init(data, id: id) { (element: Data.Element) -> _MapEntries in make(element) }
    }

    @_disfavoredOverload
    init(_ data: Data, @MapContentBuilder content: @escaping @MainActor (Data.Element) -> _MapEntries) where Data.Element: Identifiable, Data.Element.ID == ID {
        let make = content
        self.init(data) { (element: Data.Element) -> _MapEntries in make(element) }
    }
}

public extension MapContent {
    private func changed(_ change: @escaping @MainActor (inout _MapEntry) -> Void) -> _MapEntries {
        _MapEntries {
            _mapEntries.map { entry in
                var entry = entry
                change(&entry)
                return entry
            }
        }
    }

    /// What the map's `selection` is when this is chosen.
    func tag<V: Hashable>(_ tag: V) -> some MapContent { changed { $0.tag = AnyHashable(tag) } }
    func tint(_ tint: Color?) -> some MapContent { changed { $0.tint = tint.map { AnyShapeStyle($0) } ?? $0.tint } }
    func tint<S: ShapeStyle>(_ tint: S) -> some MapContent { changed { $0.tint = AnyShapeStyle(tint) } }
    func foregroundStyle(_ content: some ShapeStyle) -> some MapContent { changed { $0.tint = AnyShapeStyle(content) } }
    func stroke(_ content: some ShapeStyle, lineWidth: CGFloat = 1) -> some MapContent {
        stroke(content, style: StrokeStyle(lineWidth: lineWidth))
    }
    func stroke(lineWidth: CGFloat = 1) -> some MapContent { changed { $0.strokeStyle = StrokeStyle(lineWidth: lineWidth) } }
    func stroke(_ content: some ShapeStyle, style: StrokeStyle) -> some MapContent {
        changed {
            $0.stroke = AnyShapeStyle(content)
            $0.strokeStyle = style
        }
    }
    func strokeStyle(style: StrokeStyle) -> some MapContent { changed { $0.strokeStyle = style } }
    func annotationTitles(_ visibility: Visibility) -> some MapContent { changed { $0.hidesTitle = visibility == .hidden } }
    func annotationSubtitles(_ visibility: Visibility) -> some MapContent { self }

    /// Shapes are always above the whole map.
    func mapOverlayLevel(level: MKOverlayLevel) -> some MapContent { self }

    /// Without effect, as only Apple has the details of places.
    func mapItemDetailSelectionAccessory(_ style: MapItemDetailSelectionAccessoryStyle? = .automatic) -> some MapContent { self }
}

public struct MapItemDetailSelectionAccessoryStyle: Sendable {
    public static let automatic = Self(), callout = Self(), sheet = Self(), caption = Self()
}

// MARK: Markers

/// A balloon that points at a place, with its title below.
public struct Marker<Label: View>: MapContent {
    let icon: AnyView?
    let title: AnyView
    let coordinate: CLLocationCoordinate2D
    var item: MKMapItem?

    public var _mapEntries: [_MapEntry] {
        [_MapEntry(kind: .marker(icon: icon, title: title), places: [coordinate], tag: item.map { AnyHashable($0) })]
    }

    public init(coordinate: CLLocationCoordinate2D, @ViewBuilder label: () -> Label) {
        self.init(icon: nil, title: AnyView(label()), coordinate: coordinate)
    }

    private init(icon: AnyView?, title: AnyView, coordinate: CLLocationCoordinate2D) {
        self.icon = icon
        self.title = title
        self.coordinate = coordinate
    }

    public init(_ titleKey: LocalizedStringKey, coordinate: CLLocationCoordinate2D) where Label == Text {
        self.init(icon: nil, title: AnyView(Text(titleKey)), coordinate: coordinate)
    }
    @_disfavoredOverload
    public init(_ title: some StringProtocol, coordinate: CLLocationCoordinate2D) where Label == Text {
        self.init(icon: nil, title: AnyView(Text(verbatim: String(title))), coordinate: coordinate)
    }
    public init(_ titleKey: LocalizedStringKey, monogram: Text, coordinate: CLLocationCoordinate2D) where Label == TepCore.Label<Text, Text> {
        self.init(icon: AnyView(monogram), title: AnyView(Text(titleKey)), coordinate: coordinate)
    }
    @_disfavoredOverload
    public init(_ title: some StringProtocol, monogram: Text, coordinate: CLLocationCoordinate2D) where Label == TepCore.Label<Text, Text> {
        self.init(icon: AnyView(monogram), title: AnyView(Text(verbatim: String(title))), coordinate: coordinate)
    }
    public init(_ titleKey: LocalizedStringKey, systemImage: String, coordinate: CLLocationCoordinate2D) where Label == TepCore.Label<Text, Image> {
        self.init(icon: AnyView(Image(systemName: systemImage)), title: AnyView(Text(titleKey)), coordinate: coordinate)
    }
    @_disfavoredOverload
    public init(_ title: some StringProtocol, systemImage: String, coordinate: CLLocationCoordinate2D) where Label == TepCore.Label<Text, Image> {
        self.init(icon: AnyView(Image(systemName: systemImage)), title: AnyView(Text(verbatim: String(title))), coordinate: coordinate)
    }
    public init(_ titleKey: LocalizedStringKey, image: String, coordinate: CLLocationCoordinate2D) where Label == TepCore.Label<Text, Image> {
        self.init(icon: AnyView(Image(image).resizable().scaledToFit().padding(5)), title: AnyView(Text(titleKey)), coordinate: coordinate)
    }
    @_disfavoredOverload
    public init(_ title: some StringProtocol, image: String, coordinate: CLLocationCoordinate2D) where Label == TepCore.Label<Text, Image> {
        self.init(
            icon: AnyView(Image(image).resizable().scaledToFit().padding(5)), title: AnyView(Text(verbatim: String(title))), coordinate: coordinate)
    }
    public init(item: MKMapItem) where Label == Text {
        self.init(icon: nil, title: AnyView(Text(verbatim: item.name ?? "")), coordinate: item.placemark.coordinate)
        self.item = item
    }
}

/// Any view at a place.
public struct Annotation<Label: View, Content: View>: MapContent {
    let content: Content
    let title: Label
    let coordinate: CLLocationCoordinate2D
    let anchor: UnitPoint
    var item: MKMapItem?

    public var _mapEntries: [_MapEntry] {
        [_MapEntry(
            kind: .annotation(content: AnyView(content), anchor: anchor, title: AnyView(title)), places: [coordinate],
            tag: item.map { AnyHashable($0) })]
    }

    public init(coordinate: CLLocationCoordinate2D, anchor: UnitPoint = .center, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        title = label()
        self.coordinate = coordinate
        self.anchor = anchor
    }
    public init(_ titleKey: LocalizedStringKey, coordinate: CLLocationCoordinate2D, anchor: UnitPoint = .center, @ViewBuilder content: () -> Content) where Label == Text {
        self.init(coordinate: coordinate, anchor: anchor, content: content) { Text(titleKey) }
    }
    @_disfavoredOverload
    public init(_ title: some StringProtocol, coordinate: CLLocationCoordinate2D, anchor: UnitPoint = .center, @ViewBuilder content: () -> Content) where Label == Text {
        self.init(coordinate: coordinate, anchor: anchor, content: content) { Text(verbatim: String(title)) }
    }
    public init(item: MKMapItem, anchor: UnitPoint = .center, @ViewBuilder content: () -> Content) where Label == Text {
        self.init(coordinate: item.placemark.coordinate, anchor: anchor, content: content) { Text(verbatim: item.name ?? "") }
        self.item = item
    }
}

/// Nothing: TepUI doesn't know where the device is.
public struct UserAnnotation: MapContent {
    public init(anchor: UnitPoint = .center) {}
    public init(anchor: UnitPoint = .center, @ViewBuilder content: @escaping () -> some View) {}
    public var _mapEntries: [_MapEntry] { [] }
}

// MARK: Shapes

public struct MapCircle: MapContent {
    let center: CLLocationCoordinate2D
    let radius: CLLocationDistance

    public init(center coordinate: CLLocationCoordinate2D, radius: CLLocationDistance) {
        center = coordinate
        self.radius = radius
    }

    public var _mapEntries: [_MapEntry] {
        let around = MKCoordinateRegion(center: center, latitudinalMeters: 2 * radius, longitudinalMeters: 2 * radius)
        let north = around.span.latitudeDelta / 2, east = around.span.longitudeDelta / 2
        return [_MapEntry(kind: .circle(center, radius: radius), places: [
            CLLocationCoordinate2D(latitude: center.latitude + north, longitude: center.longitude - east),
            CLLocationCoordinate2D(latitude: center.latitude - north, longitude: center.longitude + east),
        ])]
    }
}

public struct MapPolyline: MapContent {
    public struct ContourStyle: Sendable {
        let isGeodesic: Bool
        public static let straight = Self(isGeodesic: false), geodesic = Self(isGeodesic: true)
    }

    let coordinates: [CLLocationCoordinate2D]

    public init(coordinates: [CLLocationCoordinate2D], contourStyle: ContourStyle = .straight) {
        self.coordinates = contourStyle.isGeodesic ? Self.geodesic(coordinates) : coordinates
    }
    public init(points: [MKMapPoint], contourStyle: ContourStyle = .straight) {
        self.init(coordinates: points.map(\.coordinate), contourStyle: contourStyle)
    }

    public var _mapEntries: [_MapEntry] { [_MapEntry(kind: .line(coordinates), places: coordinates)] }

    /// With places in between, along the shortest way on the globe.
    static func geodesic(_ coordinates: [CLLocationCoordinate2D]) -> [CLLocationCoordinate2D] {
        typealias Vector = SIMD3<Double>
        func vector(_ place: CLLocationCoordinate2D) -> Vector {
            let latitude = place.latitude * .pi / 180, longitude = place.longitude * .pi / 180
            return Vector(cos(latitude) * cos(longitude), cos(latitude) * sin(longitude), sin(latitude))
        }
        var path = Array(coordinates.prefix(1))
        for (from, to) in zip(coordinates, coordinates.dropFirst()) {
            let a = vector(from), b = vector(to)
            let angle = acos(min(1, max(-1, (a * b).sum())))
            let steps = Int(angle * 180 / .pi / 2)
            for step in 1..<max(1, steps) {
                let part = Double(step) / Double(steps)
                let place = (a * sin((1 - part) * angle) + b * sin(part * angle)) / sin(angle)
                var longitude = atan2(place.y, place.x) * 180 / .pi
                longitude += ((path[path.count - 1].longitude - longitude) / 360).rounded() * 360
                path.append(CLLocationCoordinate2D(latitude: asin(min(1, max(-1, place.z))) * 180 / .pi, longitude: longitude))
            }
            var end = to
            end.longitude += ((path[path.count - 1].longitude - end.longitude) / 360).rounded() * 360
            path.append(end)
        }
        return path
    }
}

public struct MapPolygon: MapContent {
    let coordinates: [CLLocationCoordinate2D]
    public init(coordinates: [CLLocationCoordinate2D]) { self.coordinates = coordinates }
    public init(points: [MKMapPoint]) { self.init(coordinates: points.map(\.coordinate)) }
    public var _mapEntries: [_MapEntry] { [_MapEntry(kind: .polygon(coordinates), places: coordinates)] }
}

// MARK: The annotations of `Map(coordinateRegion:)`

public protocol MapAnnotationProtocol: MapContent {}

public struct MapMarker: MapAnnotationProtocol {
    let coordinate: CLLocationCoordinate2D
    let tint: Color?
    public init(coordinate: CLLocationCoordinate2D, tint: Color? = nil) {
        self.coordinate = coordinate
        self.tint = tint
    }
    public var _mapEntries: [_MapEntry] {
        [_MapEntry(kind: .marker(icon: nil, title: AnyView(EmptyView())), places: [coordinate], tint: tint.map { AnyShapeStyle($0) }, hidesTitle: true)]
    }
}

public struct MapPin: MapAnnotationProtocol {
    let marker: MapMarker
    public init(coordinate: CLLocationCoordinate2D, tint: Color? = nil) { marker = MapMarker(coordinate: coordinate, tint: tint) }
    public var _mapEntries: [_MapEntry] { marker._mapEntries }
}

public struct MapAnnotation<Content: View>: MapAnnotationProtocol {
    let content: Content
    let coordinate: CLLocationCoordinate2D
    let anchor: UnitPoint
    public init(coordinate: CLLocationCoordinate2D, anchorPoint: CGPoint = CGPoint(x: 0.5, y: 0.5), @ViewBuilder content: () -> Content) {
        self.content = content()
        self.coordinate = coordinate
        anchor = UnitPoint(x: anchorPoint.x, y: anchorPoint.y)
    }
    public var _mapEntries: [_MapEntry] {
        [_MapEntry(kind: .annotation(content: AnyView(content), anchor: anchor, title: AnyView(EmptyView())), places: [coordinate], hidesTitle: true)]
    }
}

// MARK: Drawing

struct MapEntryView: View {
    let entry: _MapEntry
    let viewport: Viewport
    let isSelected: Bool
    /// Nil if the map has no selection, or this no tag.
    let select: (@MainActor () -> Void)?

    var body: some View {
        switch entry.kind {
        case let .marker(icon, title):
            at(entry.places[0], width: 200, height: 160, down: 0.5) {
                VStack(spacing: 2) {
                    chosen(balloon(icon).frame(height: 79, alignment: .bottom))
                    self.title(title).frame(height: 79, alignment: .top)
                }
            }
            .zIndex(isSelected ? 1 : 0)
        case let .annotation(content, anchor, title):
            let side = MapAnnotationView.side
            at(entry.places[0], width: side, height: side, across: anchor.x, down: anchor.y) {
                MapAnnotationView(content: chosen(content), anchor: anchor, title: entry.hidesTitle ? nil : AnyView(self.title(title)))
            }
        case .line(let places):
            path(places, closes: false).stroke(entry.stroke ?? entry.tint ?? AnyShapeStyle(Color.blue), style: entry.strokeStyle ?? StrokeStyle(lineWidth: 3))
                .frame(width: viewport.size.width, height: viewport.size.height)
        case .polygon(let places):
            shape(path(places, closes: true))
        case let .circle(center, radius):
            let middle = viewport.nearestPlace(of: center)
            let size = radius / (Mercator.equator * cos(center.latitude * .pi / 180)) * viewport.worldSize
            shape(Path(ellipseIn: CGRect(x: middle.x - size, y: middle.y - size, width: 2 * size, height: 2 * size)))
        }
    }

    /// In a box of a known size, with the point `across` and `down` it at `place`.
    private func at(_ place: CLLocationCoordinate2D, width: CGFloat, height: CGFloat, across: CGFloat = 0.5, down: CGFloat, @ViewBuilder content: () -> some View) -> some View {
        let point = viewport.nearestPlace(of: place)
        return content().frame(width: width, height: height)
            .offset(x: (point.x - width * across).rounded(), y: (point.y - height * down).rounded())
    }

    @ViewBuilder private func chosen(_ view: some View) -> some View {
        if let select { view.onTapGesture { select() } } else { view }
    }

    private func balloon(_ icon: AnyView?) -> some View {
        let side: CGFloat = isSelected ? 44 : 30
        let color = entry.tint ?? AnyShapeStyle(Color.red)
        return VStack(spacing: -4) {
            ZStack {
                Circle().fill(color)
                if let icon {
                    icon.font(.system(size: side / 2)).foregroundStyle(Color.white)
                } else {
                    Circle().fill(Color.white).frame(width: side / 3, height: side / 3)
                }
            }
            .frame(width: side, height: side)
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0))
                path.addLine(to: CGPoint(x: 12, y: 0))
                path.addLine(to: CGPoint(x: 6, y: 9))
                path.closeSubpath()
            }
            .fill(color)
            .frame(width: 12, height: 9)
        }
    }

    /// Dark on light, as maps are light also when the app is dark.
    @ViewBuilder private func title(_ title: AnyView) -> some View {
        if !entry.hidesTitle {
            title.font(.caption).foregroundStyle(Color.black).lineLimit(1).padding(.horizontal, 4)
                .background(RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.75)))
        }
    }

    private func shape(_ path: Path) -> some View {
        ZStack(alignment: .topLeading) {
            path.fill(entry.tint ?? AnyShapeStyle(Color.blue.opacity(0.3)))
                .frame(width: viewport.size.width, height: viewport.size.height)
            if entry.stroke != nil || entry.strokeStyle != nil {
                path.stroke(entry.stroke ?? AnyShapeStyle(Color.blue), style: entry.strokeStyle ?? StrokeStyle(lineWidth: 1))
                    .frame(width: viewport.size.width, height: viewport.size.height)
            }
        }
    }

    private func path(_ places: [CLLocationCoordinate2D], closes: Bool) -> Path {
        guard let first = places.first else { return Path() }
        // All in the same copy of the world.
        let shift = viewport.nearestPlace(of: first).x - viewport.place(of: first).x
        return Path { path in
            for (index, place) in places.enumerated() {
                var point = viewport.place(of: place)
                point.x += shift
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            if closes { path.closeSubpath() }
        }
    }
}

private struct MapAnnotationView<Content: View>: View {
    let content: Content
    let anchor: UnitPoint
    let title: AnyView?
    @State private var height: CGFloat = 0

    var body: some View {
        let side = MapAnnotationView<EmptyView>.side
        // The nearest of the nine places that a frame can align to.
        let alignment = Alignment(
            horizontal: anchor.x < 0.25 ? .leading : anchor.x > 0.75 ? .trailing : .center,
            vertical: anchor.y < 0.25 ? .top : anchor.y > 0.75 ? .bottom : .center)
        ZStack(alignment: .topLeading) {
            content
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                .frame(width: side, height: side, alignment: alignment)
            if let title {
                title.frame(width: side, height: 24, alignment: .top)
                    .offset(x: side * (anchor.x - 0.5), y: side * anchor.y + height * (1 - anchor.y) + 2)
            }
        }
    }
}

extension MapAnnotationView where Content == EmptyView {
    static var side: CGFloat { 300 }
}

extension Viewport {
    /// In the copy of the world whose place is nearest to the middle.
    func nearestPlace(of coordinate: CLLocationCoordinate2D) -> CGPoint {
        var place = place(of: coordinate)
        place.x += ((Double(size.width) / 2 - place.x) / worldSize).rounded() * worldSize
        return place
    }
}
