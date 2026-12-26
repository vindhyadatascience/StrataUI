import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import TepCore
@testable import TepMapKit

// Maps as apps write them, without a network.

@MainActor @Observable
private final class MapModel {
    var position = MapCameraPosition.region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 10, longitude: 20), latitudinalMeters: 5000, longitudinalMeters: 5000))
    var seen: [MapCameraUpdateContext] = []
    var item: MKMapItem?
}

@Suite("MapKit stand-in") @MainActor
struct MapTests {
    typealias Place = CLLocationCoordinate2D
    private let paris = Place(latitude: 48.8584, longitude: 2.2945)

    final class Asked: @unchecked Sendable {
        private let lock = NSLock()
        private var all: [URLRequest] = []
        var requests: [URLRequest] { lock.withLock { all } }
        func add(_ request: URLRequest) { lock.withLock { all.append(request) } }
    }

    private func source(_ asked: Asked = Asked()) -> MapTileSource {
        var source = MapTileSource(urlTemplate: "https://\(UUID().uuidString).test/{z}/{x}/{y}.png", credit: "© Test maps", creditURL: URL(string: "https://maps.test"))
        source.load = { asked.add(URLRequest(url: $0)); return Data([1]) }
        return source
    }

    private func close(_ a: Double, _ b: Double, _ slack: Double = 0.001) -> Bool { abs(a - b) <= slack }

    @Test("Places, regions, cameras and tiles agree with each other")
    func geometry() {
        let size = CGSize(width: 800, height: 600)
        let point = Mercator.point(Place(latitude: 0, longitude: 0))
        #expect(close(point.x, 0.5) && close(point.y, 0.5))
        let back = MKMapPoint(paris).coordinate
        #expect(close(back.latitude, paris.latitude, 1e-6) && close(back.longitude, paris.longitude, 1e-6))

        let region = MKCoordinateRegion(center: paris, latitudinalMeters: 3000, longitudinalMeters: 1000)
        let viewport = Viewport(region, size: size)
        #expect(close(viewport.metersPerPoint * 600, 3000, 10)) // the taller side decides
        let camera = Viewport(viewport.camera, size: size)
        #expect(close(camera.zoom, viewport.zoom) && close(camera.center.x, viewport.center.x, 1e-9))
        let corner = viewport.coordinate(at: CGPoint(x: 10, y: 20)), place = viewport.place(of: corner)
        #expect(close(place.x, 10) && close(place.y, 20))
        let zoomed = viewport.zoomed(by: 1, at: CGPoint(x: 10, y: 20), in: 0...20)
        #expect(close(zoomed.place(of: corner).x, 10) && close(zoomed.place(of: corner).y, 20))

        // The Eiffel Tower's tile, as published by OpenStreetMap's own formula.
        let tower = Viewport(center: Mercator.point(paris), zoom: 15, size: CGSize(width: 1, height: 1))
        #expect(MapTileLayer.layout(tower, maximumZoom: 19).tiles.first?.tile == MapTile(z: 15, x: 16592, y: 11272))
        #expect(MapTileSource.openStreetMap.url(of: MapTile(z: 15, x: 16592, y: 11272))?.absoluteString == "https://tile.openstreetmap.org/15/16592/11272.png")
    }

    @Test("Tiles cover the view without gaps, and only the view", arguments: [0.0, 0.4, 3.3, 7.5, 12.9, 20])
    func cover(zoom: Double) {
        let viewport = Viewport(center: CGPoint(x: 0.98, y: 0.4), zoom: zoom, size: CGSize(width: 700, height: 500)).limited(to: 0...20)
        let (tiles, origin) = MapTileLayer.layout(viewport, maximumZoom: 19)
        let left = tiles.map(\.frame.minX).min()! + origin.x, right = tiles.map(\.frame.maxX).max()! + origin.x
        #expect(left <= 0.5 && right >= 699.5)
        if viewport.worldSize >= 500 {
            #expect(tiles.map(\.frame.minY).min()! + origin.y <= 0.5 && tiles.map(\.frame.maxY).max()! + origin.y >= 499.5)
        }
        let area = tiles.reduce(0) { $0 + $1.frame.width * $1.frame.height }
        #expect(close(area, (right - left) * (tiles.map(\.frame.maxY).max()! - tiles.map(\.frame.minY).min()!), 1))
        #expect(tiles.allSatisfy { $0.tile.x >= 0 && $0.tile.x < 1 << $0.tile.z && $0.tile.y >= 0 && $0.tile.y < 1 << $0.tile.z })
        #expect(tiles.count <= 30)
        #expect(Set(tiles.map(\.id)).count == tiles.count)
    }

    @Test("Tiles are kept, checked again once they are old, and used without a network")
    func files() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tiles-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let asked = Asked(), url = URL(string: "https://maps.test/1/1/1.png")!
        let files = MapTileFiles(folder: folder) { request in
            asked.add(request)
            switch asked.requests.count {
            case 1: return .init(status: 200, headers: ["ETag": "\"a\"", "Cache-Control": "public, max-age=60"], data: Data([7]))
            case 2: return .init(status: 304, headers: [:], data: Data())
            default: throw URLError(.notConnectedToInternet)
            }
        }
        let start = Date()
        #expect(try await files.data(url, userAgent: "Trails/1", now: start) == Data([7]))
        #expect(try await files.data(url, userAgent: "Trails/1", now: start + 59) == Data([7]))
        #expect(asked.requests.count == 1)
        #expect(asked.requests[0].value(forHTTPHeaderField: "User-Agent") == "Trails/1")
        #expect(asked.requests[0].value(forHTTPHeaderField: "Referer") == nil)
        #expect(try await files.data(url, userAgent: "Trails/1", now: start + 61) == Data([7]))
        #expect(asked.requests.count == 2 && asked.requests[1].value(forHTTPHeaderField: "If-None-Match") == "\"a\"")
        // Without a date from the server, for a week.
        #expect(try await files.data(url, userAgent: "Trails/1", now: start + 6 * 86_400) == Data([7]))
        #expect(asked.requests.count == 2)
        #expect(try await files.data(url, userAgent: "Trails/1", now: start + 9 * 86_400) == Data([7]))
        #expect(asked.requests.count == 3)
        await #expect(throws: (any Error).self) { try await files.data(URL(string: "https://maps.test/other")!, userAgent: "Trails/1") }
        #expect(MapTileFiles.expiry(["expires": "Thu, 01 Jan 2026 00:00:10 GMT"], now: start).timeIntervalSince1970 == 1_767_225_610)
        #expect(MapTileSource.appUserAgent.contains("TepUI-MapKit") && !MapTileSource.appUserAgent.hasPrefix(" "))
    }

    // MARK: Views

    private struct Trail: Identifiable {
        let id: Int
        let name: String
        let place: Place
    }

    private func texts(_ backend: MockBackend) -> [String] {
        backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text)
    }

    @Test("Markers, annotations, shapes, the credit and the tiles are drawn")
    func drawing() async throws {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend), asked = Asked()
        let trails = [Trail(id: 1, name: "Falls", place: Place(latitude: 48.86, longitude: 2.29)), Trail(id: 2, name: "Woods", place: Place(latitude: 48.85, longitude: 2.31))]
        let showsWalk = true
        reconciler.mount(
            Map(initialPosition: .automatic) {
                ForEach(trails) { trail in
                    Marker(trail.name, systemImage: "leaf", coordinate: trail.place).tint(.green)
                }
                ForEach(trails) { trail in
                    if trail.id == 2 { Annotation("Camp", coordinate: trail.place) { Text(verbatim: "tent") } }
                }
                if showsWalk { MapPolyline(coordinates: trails.map(\.place)).stroke(.blue, lineWidth: 4) }
                MapCircle(center: paris, radius: 200).foregroundStyle(.red.opacity(0.2))
                UserAnnotation()
            }
            .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
            .mapControls { MapScaleView(); MapCompass(); MapUserLocationButton() }
            .mapTileSource(source(asked))
            .frame(width: 600, height: 400))
        reconciler.flushIfNeeded()
        let shown = texts(backend)
        for text in ["Falls", "Woods", "Camp", "tent", "© Test maps"] { #expect(shown.contains(text), "\(text) in \(shown)") }
        #expect(shown.contains { $0.hasSuffix(" m") || $0.hasSuffix(" km") })
        #expect(backend.findFirst(kind: .link)?.descriptor.properties.urlString == "https://maps.test")
        for _ in 0..<400 where backend.findWidgets(where: { $0.descriptor.kind == .image && $0.descriptor.properties.imageData == Data([1]) }).isEmpty {
            try await Task.sleep(for: .milliseconds(5))
            reconciler.flushIfNeeded()
        }
        #expect(!asked.requests.isEmpty)
        #expect(!backend.findWidgets { $0.descriptor.kind == .image && $0.descriptor.properties.imageData == Data([1]) }.isEmpty)
    }

    @Test("Zooming tells the binding and the app, and a new position wins")
    func moving() throws {
        struct Screen: View {
            @Bindable var model: MapModel
            let source: MapTileSource
            var body: some View {
                Map(position: $model.position) { Marker("A", coordinate: Place(latitude: 10, longitude: 20)) }
                    .onMapCameraChange { model.seen.append($0) }
                    .mapTileSource(source).frame(width: 500, height: 500)
            }
        }
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend), model = MapModel()
        reconciler.mount(Screen(model: model, source: source()))
        reconciler.flushIfNeeded()
        let before = try #require(model.seen.last)
        #expect(close(before.region.center.latitude, 10) && !model.position.positionedByUser)
        let button = try #require(backend.findWidgets { $0.descriptor.properties.accessibilityLabel == "Zoom in" }.first)
        backend.tap(button.handle)
        reconciler.flushIfNeeded()
        #expect(model.position.positionedByUser && model.position.camera == nil)
        let after = try #require(model.seen.last)
        #expect(close(after.region.span.longitudeDelta, before.region.span.longitudeDelta / 2, 1e-6))
        model.position = .camera(MapCamera(centerCoordinate: Place(latitude: -30, longitude: 5), distance: 9000))
        reconciler.flushIfNeeded()
        #expect(close(try #require(model.seen.last).camera.centerCoordinate.latitude, -30) && close(model.seen.last!.camera.distance, 9000, 1))
    }

    @Test("Dragging and pinching move the map, also with a constant region")
    func gestures() throws {
        let region = MKCoordinateRegion(center: paris, latitudinalMeters: 1000, longitudinalMeters: 1000)
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        var seen: [MKCoordinateRegion] = [], ends = 0
        reconciler.mount(
            Map(coordinateRegion: .constant(region), annotationItems: [Trail(id: 1, name: "a", place: paris)]) { MapMarker(coordinate: $0.place, tint: .blue) }
                .onMapCameraChange(frequency: .continuous) { seen.append($0.region) }
                .onMapCameraChange { ends += 1 }
                .mapTileSource(source()).frame(width: 400, height: 400))
        reconciler.flushIfNeeded()
        func gesture(_ kind: String) throws -> WidgetHandle {
            try #require(backend.findWidgets { $0.descriptor.properties.gestureKind == kind }.first).handle
        }
        let drag = try gesture("drag")
        for (phase, x) in [(GestureEvent.Phase.changed, 50.0), (.changed, 100), (.ended, 100)] {
            backend.sendGestureEvent(drag, event: GestureEvent(kind: .drag, phase: phase, startX: 0, startY: 0, x: x, y: 0))
            reconciler.flushIfNeeded()
        }
        let moved = try #require(seen.last)
        #expect(close(moved.center.longitude, paris.longitude - moved.span.longitudeDelta / 4, 1e-5))
        #expect(ends == 2)
        let pinch = try gesture("magnification")
        for (phase, scale) in [(GestureEvent.Phase.changed, 1.5), (.changed, 2), (.ended, 2)] {
            backend.sendGestureEvent(pinch, event: GestureEvent(kind: .magnification, phase: phase, scale: scale))
            reconciler.flushIfNeeded()
        }
        #expect(close(try #require(seen.last).span.longitudeDelta, moved.span.longitudeDelta / 2, 1e-6))
        #expect(close(seen.last!.center.longitude, moved.center.longitude, 1e-6))
    }

    @Test("A wheel zooms around the pointer, and the camera is told once it stops")
    func wheel() async throws {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        let region = MKCoordinateRegion(center: paris, latitudinalMeters: 1000, longitudinalMeters: 1000)
        var seen: [MKCoordinateRegion] = [], ends = 0
        reconciler.mount(
            Map(initialPosition: .region(region))
                .onMapCameraChange(frequency: .continuous) { seen.append($0.region) }
                .onMapCameraChange { _ in ends += 1 }
                .mapTileSource(source()).frame(width: 400, height: 400))
        reconciler.flushIfNeeded()
        let before = try #require(seen.last), endsBefore = ends
        let wheel = try #require(backend.findWidgets { $0.descriptor.properties.gestureKind == "scrollWheel" }.first).handle
        // Two notches away from the person, with the pointer at the right edge.
        for _ in 0..<2 {
            backend.sendGestureEvent(wheel, event: GestureEvent(kind: .scrollWheel, phase: .changed, x: 400, y: 200, deltaX: 0, deltaY: -1))
            reconciler.flushIfNeeded()
        }
        let after = try #require(seen.last), span = before.span.longitudeDelta
        #expect(close(after.span.longitudeDelta, span / 2, 1e-6))
        #expect(close(after.center.longitude + after.span.longitudeDelta / 2, before.center.longitude + span / 2, 1e-6))
        #expect(ends == endsBefore)
        for _ in 0..<100 where ends == endsBefore {
            try await Task.sleep(for: .milliseconds(20))
            reconciler.flushIfNeeded()
        }
        #expect(ends == endsBefore + 1)
    }

    @Test("Choosing a marker sets the selection, and a map without gestures has none")
    func selection() throws {
        struct Screen: View {
            @Bindable var model: MapModel
            let items: [MKMapItem]
            let source: MapTileSource
            var body: some View {
                MapReader { proxy in
                    Map(interactionModes: [], selection: $model.item) {
                        ForEach(items, id: \.self) { Marker(item: $0) }.mapItemDetailSelectionAccessory()
                    }
                    .overlay { Text(verbatim: proxy.convert(CGPoint(x: 1, y: 1), from: .local) == nil ? "none" : "place") }
                }
                .mapTileSource(source).frame(width: 300, height: 300)
            }
        }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: paris))
        item.name = "Tower"
        #expect(item.websiteURL?.absoluteString == "https://www.openstreetmap.org/?mlat=48.8584&mlon=2.2945#map=16/48.8584/2.2945")
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend), model = MapModel()
        reconciler.mount(Screen(model: model, items: [item], source: source()))
        reconciler.flushIfNeeded()
        #expect(texts(backend).contains("Tower"))
        let kinds = Set(backend.findWidgets { _ in true }.compactMap(\.descriptor.properties.gestureKind))
        #expect(kinds.isDisjoint(with: ["drag", "magnification", "scrollWheel"]), "\(kinds)")
        #expect(backend.findWidgets { $0.descriptor.properties.accessibilityLabel == "Zoom in" }.isEmpty)
        let taps = backend.findWidgets { $0.descriptor.properties.gestureKind == "tap" }
        #expect(taps.count == 2) // the marker, and the map around it
        for tap in taps where model.item == nil { backend.tap(tap.handle); reconciler.flushIfNeeded() }
        #expect(model.item === item)
        for tap in taps where model.item != nil { backend.tap(tap.handle); reconciler.flushIfNeeded() }
        #expect(model.item == nil)
    }

    @Test("The shortest way on the globe has places in between")
    func geodesic() {
        let line = MapPolyline.geodesic([Place(latitude: 40, longitude: -74), Place(latitude: 40, longitude: 116)])
        #expect(line.count > 20 && line.map(\.latitude).max()! > 80)
        #expect(zip(line, line.dropFirst()).allSatisfy { abs($0.longitude - $1.longitude) <= 180 })
        #expect(MapScaleView.distance(metersPerPoint: 7.3) == 500)
    }
}
