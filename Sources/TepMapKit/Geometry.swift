// Places on a map. North is up, and maps are flat, in the Mercator projection that map tiles use.

import Foundation
@_exported import TepCoreLocation

public let MKMapSizeWorld = MKMapSize(width: 268_435_456, height: 268_435_456)

public struct MKCoordinateSpan: Sendable {
    public var latitudeDelta: CLLocationDegrees
    public var longitudeDelta: CLLocationDegrees

    public init() { self.init(latitudeDelta: 0, longitudeDelta: 0) }
    public init(latitudeDelta: CLLocationDegrees, longitudeDelta: CLLocationDegrees) {
        self.latitudeDelta = latitudeDelta
        self.longitudeDelta = longitudeDelta
    }
}

public struct MKCoordinateRegion: Sendable {
    public var center: CLLocationCoordinate2D
    public var span: MKCoordinateSpan

    public init() { self.init(center: CLLocationCoordinate2D(), span: MKCoordinateSpan()) }
    public init(center: CLLocationCoordinate2D, span: MKCoordinateSpan) {
        self.center = center
        self.span = span
    }

    public init(center: CLLocationCoordinate2D, latitudinalMeters: CLLocationDistance, longitudinalMeters: CLLocationDistance) {
        let metersPerDegree = Mercator.equator / 360
        let shrink = max(0.01, cos(center.latitude * .pi / 180))
        self.init(center: center, span: MKCoordinateSpan(
            latitudeDelta: min(180, latitudinalMeters / metersPerDegree),
            longitudeDelta: min(360, longitudinalMeters / (metersPerDegree * shrink))))
    }

    public init(_ rect: MKMapRect) {
        let top = MKMapPoint(x: rect.minX, y: rect.minY).coordinate, bottom = MKMapPoint(x: rect.maxX, y: rect.maxY).coordinate
        self.init(
            center: MKMapPoint(x: rect.midX, y: rect.midY).coordinate,
            span: MKCoordinateSpan(latitudeDelta: top.latitude - bottom.latitude, longitudeDelta: rect.width / MKMapSizeWorld.width * 360))
    }

    /// `MKCoordinateRegion` isn't `Equatable`, as in MapKit.
    var numbers: [Double] { [center.latitude, center.longitude, span.latitudeDelta, span.longitudeDelta] }
}

public func MKCoordinateRegionMakeWithDistance(
    _ center: CLLocationCoordinate2D, _ latitudinalMeters: CLLocationDistance, _ longitudinalMeters: CLLocationDistance
) -> MKCoordinateRegion {
    MKCoordinateRegion(center: center, latitudinalMeters: latitudinalMeters, longitudinalMeters: longitudinalMeters)
}

public struct MKMapPoint: Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init() { self.init(x: 0, y: 0) }
    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
    public init(_ coordinate: CLLocationCoordinate2D) {
        let point = Mercator.point(coordinate)
        self.init(x: point.x * MKMapSizeWorld.width, y: point.y * MKMapSizeWorld.height)
    }

    public var coordinate: CLLocationCoordinate2D {
        Mercator.coordinate(CGPoint(x: x / MKMapSizeWorld.width, y: y / MKMapSizeWorld.height))
    }

    public func distance(to point: MKMapPoint) -> CLLocationDistance {
        let here = coordinate, there = point.coordinate
        return CLLocation(latitude: here.latitude, longitude: here.longitude)
            .distance(from: CLLocation(latitude: there.latitude, longitude: there.longitude))
    }
}

public struct MKMapSize: Equatable, Sendable {
    public var width: Double
    public var height: Double

    public init() { self.init(width: 0, height: 0) }
    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

public struct MKMapRect: Equatable, Sendable {
    public var origin: MKMapPoint
    public var size: MKMapSize

    public static let world = MKMapRect(origin: MKMapPoint(), size: MKMapSizeWorld)
    public static let null = MKMapRect(x: .infinity, y: .infinity, width: 0, height: 0)

    public init() { self.init(origin: MKMapPoint(), size: MKMapSize()) }
    public init(origin: MKMapPoint, size: MKMapSize) {
        self.origin = origin
        self.size = size
    }
    public init(x: Double, y: Double, width: Double, height: Double) {
        self.init(origin: MKMapPoint(x: x, y: y), size: MKMapSize(width: width, height: height))
    }

    init(_ region: MKCoordinateRegion) {
        let north = min(region.center.latitude + region.span.latitudeDelta / 2, 90)
        let south = max(region.center.latitude - region.span.latitudeDelta / 2, -90)
        let start = MKMapPoint(CLLocationCoordinate2D(latitude: north, longitude: region.center.longitude - region.span.longitudeDelta / 2))
        let bottom = MKMapPoint(CLLocationCoordinate2D(latitude: south, longitude: 0)).y
        self.init(x: start.x, y: start.y, width: region.span.longitudeDelta / 360 * MKMapSizeWorld.width, height: bottom - start.y)
    }

    public var minX: Double { origin.x }
    public var minY: Double { origin.y }
    public var midX: Double { origin.x + size.width / 2 }
    public var midY: Double { origin.y + size.height / 2 }
    public var maxX: Double { origin.x + size.width }
    public var maxY: Double { origin.y + size.height }
    public var width: Double { size.width }
    public var height: Double { size.height }
    public var isNull: Bool { origin.x.isInfinite || origin.y.isInfinite }
    public var isEmpty: Bool { isNull || (width == 0 && height == 0) }

    public func contains(_ point: MKMapPoint) -> Bool {
        point.x >= minX && point.x < maxX && point.y >= minY && point.y < maxY
    }

    public func union(_ other: MKMapRect) -> MKMapRect {
        if isNull { return other }
        if other.isNull { return self }
        let x = min(minX, other.minX), y = min(minY, other.minY)
        return MKMapRect(x: x, y: y, width: max(maxX, other.maxX) - x, height: max(maxY, other.maxY) - y)
    }

    public func insetBy(dx: Double, dy: Double) -> MKMapRect {
        MKMapRect(x: minX + dx, y: minY + dy, width: width - 2 * dx, height: height - 2 * dy)
    }
}

enum Mercator {
    static let equator = 40_075_016.686
    static let highestLatitude = 85.051_128_78

    /// From 0 in the north-west to 1 in the south-east.
    static func point(_ coordinate: CLLocationCoordinate2D) -> CGPoint {
        let latitude = min(max(coordinate.latitude, -highestLatitude), highestLatitude) * .pi / 180
        return CGPoint(x: (coordinate.longitude + 180) / 360, y: (1 - log(tan(latitude) + 1 / cos(latitude)) / .pi) / 2)
    }

    static func coordinate(_ point: CGPoint) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: atan(sinh(.pi * (1 - 2 * Double(point.y)))) * 180 / .pi, longitude: Double(point.x) * 360 - 180)
    }
}

/// What part of the world a view shows.
struct Viewport: Equatable {
    /// Tiles are this wide at a whole zoom level.
    static let tileSize = 256.0

    /// In `Mercator` points.
    var center: CGPoint
    /// 0 has the world in one tile, and each level after it is twice as large.
    var zoom: Double
    var size: CGSize

    var worldSize: Double { Self.tileSize * pow(2, zoom) }

    func place(of coordinate: CLLocationCoordinate2D) -> CGPoint {
        let point = Mercator.point(coordinate)
        return CGPoint(x: (point.x - center.x) * worldSize + size.width / 2, y: (point.y - center.y) * worldSize + size.height / 2)
    }

    func coordinate(at place: CGPoint) -> CLLocationCoordinate2D {
        Mercator.coordinate(CGPoint(
            x: center.x + (place.x - size.width / 2) / worldSize, y: center.y + (place.y - size.height / 2) / worldSize))
    }

    var metersPerPoint: Double {
        Mercator.equator * cos(Mercator.coordinate(center).latitude * .pi / 180) / worldSize
    }

    var rect: MKMapRect {
        let scale = MKMapSizeWorld.width / worldSize
        let width = Double(size.width) * scale, height = Double(size.height) * scale
        return MKMapRect(
            x: center.x * MKMapSizeWorld.width - width / 2, y: center.y * MKMapSizeWorld.height - height / 2, width: width, height: height)
    }

    var region: MKCoordinateRegion {
        var region = MKCoordinateRegion(rect)
        region.center = Mercator.coordinate(center)
        return region
    }

    /// A camera sees 30 degrees from top to bottom.
    static let heightPerDistance = 2 * tan(15 * Double.pi / 180)

    var camera: MapCamera {
        MapCamera(centerCoordinate: Mercator.coordinate(center), distance: metersPerPoint * Double(size.height) / Self.heightPerDistance)
    }

    init(center: CGPoint, zoom: Double, size: CGSize) {
        self.center = center
        self.zoom = zoom
        self.size = size
    }

    init(_ camera: MapCamera, size: CGSize) {
        let center = Mercator.point(camera.centerCoordinate)
        let meters = max(1, camera.distance) * Self.heightPerDistance / max(1, Double(size.height))
        let world = Mercator.equator * cos(Mercator.coordinate(center).latitude * .pi / 180) / meters
        self.init(center: center, zoom: log2(world / Self.tileSize), size: size)
    }

    /// All of `rect`, in the middle.
    init(_ rect: MKMapRect, size: CGSize, margin: Double = 0) {
        let width = max(1, Double(size.width) - 2 * margin), height = max(1, Double(size.height) - 2 * margin)
        let scale = max(rect.width / width, rect.height / height, 1e-3)
        self.init(
            center: CGPoint(x: rect.midX / MKMapSizeWorld.width, y: rect.midY / MKMapSizeWorld.height),
            zoom: log2(MKMapSizeWorld.width / scale / Self.tileSize), size: size)
    }

    init(_ region: MKCoordinateRegion, size: CGSize) {
        self.init(MKMapRect(region), size: size)
        center = Mercator.point(region.center)
    }

    func moved(by translation: CGSize) -> Viewport {
        var moved = self
        moved.center.x -= translation.width / worldSize
        moved.center.y -= translation.height / worldSize
        return moved
    }

    /// Zoomed by `levels`, with what is at `place` staying there.
    func zoomed(by levels: Double, at place: CGPoint, in range: ClosedRange<Double>) -> Viewport {
        var zoomed = self
        zoomed.zoom = min(max(zoom + levels, range.lowerBound), range.upperBound)
        let x = Double(place.x - size.width / 2), y = Double(place.y - size.height / 2)
        zoomed.center.x += x / worldSize - x / zoomed.worldSize
        zoomed.center.y += y / worldSize - y / zoomed.worldSize
        return zoomed
    }

    /// With no more than the world in it.
    func limited(to range: ClosedRange<Double>) -> Viewport {
        var limited = self
        limited.zoom = min(max(zoom, range.lowerBound), range.upperBound)
        limited.center.x -= limited.center.x.rounded(.down)
        let half = Double(size.height) / 2 / limited.worldSize
        limited.center.y = half >= 0.5 ? 0.5 : min(max(limited.center.y, half), 1 - half)
        return limited
    }
}
