// The pictures that a map is made of, from OpenStreetMap or from another server.

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import TepCore

/// Where a map gets its pictures from: any server with square tiles in the usual `z/x/y` numbering.
public struct MapTileSource: Sendable {
    /// With `{z}`, `{x}` and `{y}`, and a key if the server needs one. A `file:` URL is for an app's own tiles.
    public var urlTemplate: String
    /// Always shown in a corner of the map.
    public var credit: String
    public var creditURL: URL?
    public var maximumZoom: Int
    /// How the app introduces itself to the server.
    public var userAgent: String
    /// Instead of the network and the files, for tests.
    var load: (@Sendable (URL) async throws -> Data)?

    public init(urlTemplate: String, credit: String, creditURL: URL? = nil, maximumZoom: Int = 19, userAgent: String? = nil) {
        self.urlTemplate = urlTemplate
        self.credit = credit
        self.creditURL = creditURL
        self.maximumZoom = maximumZoom
        self.userAgent = userAgent ?? Self.appUserAgent
    }

    /// OpenStreetMap's own server. It is free, run on donations, and may refuse apps that use it a lot:
    /// see https://operations.osmfoundation.org/policies/tiles/
    public static var openStreetMap: MapTileSource {
        MapTileSource(
            urlTemplate: "https://tile.openstreetmap.org/{z}/{x}/{y}.png", credit: "© OpenStreetMap contributors",
            creditURL: URL(string: "https://www.openstreetmap.org/copyright"))
    }

    /// The app, by the ID of its package or the name of its program, and TepUI.
    static var appUserAgent: String {
        let environment = ProcessInfo.processInfo.environment
        let names = [environment["TEPUI_APP_ID"], environment["FLATPAK_ID"], Bundle.main.bundleIdentifier, ProcessInfo.processInfo.processName]
        let name = names.lazy.compactMap { $0 }.first { !$0.isEmpty } ?? "app"
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let product = [name, version].compactMap { $0 }.map { part in
            String(part.map { $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) ? $0 : "-" })
        }.joined(separator: "/")
        return product + " TepUI-MapKit (+https://github.com/vindhyadatascience/TepUI)"
    }

    func url(of tile: MapTile) -> URL? {
        URL(string: urlTemplate
            .replacingOccurrences(of: "{z}", with: "\(tile.z)")
            .replacingOccurrences(of: "{x}", with: "\(tile.x)")
            .replacingOccurrences(of: "{y}", with: "\(tile.y)"))
    }
}

struct MapTile: Hashable, Sendable {
    var z: Int
    var x: Int
    var y: Int

    /// The tile `levels` further out that has this one in it.
    func ancestor(_ levels: Int) -> MapTile { MapTile(z: z - levels, x: x >> levels, y: y >> levels) }
}

/// The tiles that have been seen lately.
@MainActor
final class MapTileMemory {
    static let shared = MapTileMemory()
    private var images: [URL: Image] = [:]
    private var order: [URL] = []
    var limit = 300

    func image(_ url: URL?) -> Image? { url.flatMap { images[$0] } }

    func load(_ url: URL, from source: MapTileSource) async throws -> Image {
        if let image = images[url] { return image }
        let data = if let load = source.load { try await load(url) } else { try await MapTileFiles.shared.data(url, userAgent: source.userAgent) }
        let image = Image(data: data)
        if images.updateValue(image, forKey: url) == nil { order.append(url) }
        if order.count > limit {
            for old in order.prefix(order.count - limit) { images[old] = nil }
            order.removeFirst(order.count - limit)
        }
        return image
    }
}

/// Tiles on disk, kept as long as the server says, or for a week.
actor MapTileFiles {
    struct Response: Sendable {
        var status: Int
        var headers: [String: String]
        var data: Data
    }

    struct Note: Codable {
        var expires: Date
        var tag: String?
        var modified: String?
    }

    static let shared = MapTileFiles(folder: URL.cachesDirectory.appendingPathComponent("tepui-map-tiles"))

    private let folder: URL
    private let limit: Int
    private let fetch: @Sendable (URLRequest) async throws -> Response
    private var running: [URL: Task<Data, any Error>] = [:]
    private var written = 0

    init(folder: URL, limit: Int = 100_000_000, fetch: @escaping @Sendable (URLRequest) async throws -> Response = MapTileFiles.fetch) {
        self.folder = folder
        self.limit = limit
        self.fetch = fetch
    }

    func data(_ url: URL, userAgent: String, now: Date = Date()) async throws -> Data {
        if url.isFileURL { return try Data(contentsOf: url) }
        // Two maps may want the same tile at once.
        if let task = running[url] { return try await task.value }
        let task = Task { try await load(url, userAgent: userAgent, now: now) }
        running[url] = task
        defer { running[url] = nil }
        return try await task.value
    }

    private func load(_ url: URL, userAgent: String, now: Date) async throws -> Data {
        let file = folder.appendingPathComponent(Self.name(of: url))
        let noteFile = file.appendingPathExtension("json")
        let kept = try? Data(contentsOf: file)
        let note = kept == nil ? nil : (try? Data(contentsOf: noteFile)).flatMap { try? JSONDecoder().decode(Note.self, from: $0) }
        if let kept, let note, note.expires > now { return kept }

        var request = URLRequest(url: url, timeoutInterval: 30)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        if let tag = note?.tag { request.setValue(tag, forHTTPHeaderField: "If-None-Match") }
        if let modified = note?.modified { request.setValue(modified, forHTTPHeaderField: "If-Modified-Since") }
        let response: Response
        do { response = try await fetch(request) } catch {
            if let kept { return kept } // Better old than nothing, without a network.
            throw error
        }
        let headers = Dictionary(response.headers.map { ($0.key.lowercased(), $0.value) }) { $1 }
        let data: Data
        switch response.status {
        case 304 where kept != nil: data = kept!
        case 200..<300 where !response.data.isEmpty: data = response.data
        default:
            if let kept { return kept }
            throw ImageLoaderError.invalidResponse
        }
        let new = Note(
            expires: Self.expiry(headers, now: now), tag: headers["etag"] ?? note?.tag, modified: headers["last-modified"] ?? note?.modified)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if response.status != 304 { try? data.write(to: file, options: .atomic) }
        try? JSONEncoder().encode(new).write(to: noteFile, options: .atomic)
        if written % 200 == 0 { prune() }
        written += 1
        return data
    }

    /// Removes the oldest files once there are too many.
    private func prune() {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey]
        let files = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))) ?? []).map { file in
            let values = try? file.resourceValues(forKeys: keys)
            return (file: file, size: values?.fileSize ?? 0, date: values?.contentModificationDate ?? .distantPast)
        }
        var size = files.reduce(0) { $0 + $1.size }
        guard size > limit else { return }
        for old in files.sorted(by: { $0.date < $1.date }) where size > limit * 3 / 4 {
            try? FileManager.default.removeItem(at: old.file)
            size -= old.size
        }
    }

    static func name(of url: URL) -> String {
        // FNV-1a, as `hashValue` is another one each time an app starts.
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in url.absoluteString.utf8 { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3 }
        return String(hash, radix: 16)
    }

    static func expiry(_ headers: [String: String], now: Date) -> Date {
        for part in (headers["cache-control"] ?? "").lowercased().split(separator: ",") {
            let pair = part.split(separator: "=").map { $0.trimmingCharacters(in: .whitespaces) }
            if pair.count == 2, pair[0] == "max-age", let seconds = Double(pair[1]) {
                return now + max(0, seconds - (Double(headers["age"] ?? "") ?? 0))
            }
        }
        if let date = headers["expires"] {
            let format = DateFormatter()
            format.locale = Locale(identifier: "en_US_POSIX")
            format.timeZone = TimeZone(secondsFromGMT: 0)
            format.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
            if let date = format.date(from: date) { return date }
        }
        return now + 7 * 86_400
    }

    /// Without `URLCache`, as the files here do its work.
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }()

    @Sendable static func fetch(_ request: URLRequest) async throws -> Response {
        try await withCheckedThrowingContinuation { continuation in
            session.dataTask(with: request) { data, response, error in
                guard let http = response as? HTTPURLResponse else {
                    return continuation.resume(throwing: error ?? ImageLoaderError.invalidResponse)
                }
                let headers = Dictionary(http.allHeaderFields.map { ("\($0.key)", "\($0.value)") }) { $1 }
                continuation.resume(returning: Response(status: http.statusCode, headers: headers, data: data ?? Data()))
            }.resume()
        }
    }
}

/// The tiles of a map, which move together.
struct MapTileLayer: View {
    let viewport: Viewport
    let source: MapTileSource

    struct Placed: Identifiable {
        /// Columns go on past the edge of the world, so that it repeats.
        struct ID: Hashable { var z: Int, column: Int, row: Int }
        let id: ID
        let tile: MapTile
        let frame: CGRect
    }

    /// The tiles in view, placed from the first one's corner, and where that is.
    static func layout(_ viewport: Viewport, maximumZoom: Int) -> (tiles: [Placed], origin: CGPoint) {
        guard viewport.size.width > 0, viewport.size.height > 0 else { return ([], .zero) }
        let z = min(max(Int(viewport.zoom.rounded()), 0), maximumZoom)
        let count = 1 << z
        let side = viewport.worldSize / Double(count)
        let left = viewport.center.x * viewport.worldSize - viewport.size.width / 2
        let top = viewport.center.y * viewport.worldSize - viewport.size.height / 2
        let columns = Int((left / side).rounded(.down))...Int(((left + viewport.size.width) / side).rounded(.up)) - 1
        let firstRow = max(0, Int((top / side).rounded(.down)))
        let lastRow = min(count - 1, Int(((top + viewport.size.height) / side).rounded(.up)) - 1)
        guard firstRow <= lastRow else { return ([], .zero) }
        // On whole points, so that there are no gaps.
        func edge(_ index: Int) -> Double { (Double(index) * side).rounded() }
        let tiles = (firstRow...lastRow).flatMap { row in
            columns.map { column in
                Placed(
                    id: .init(z: z, column: column, row: row),
                    tile: MapTile(z: z, x: ((column % count) + count) % count, y: row),
                    frame: CGRect(
                        x: edge(column - columns.lowerBound), y: edge(row - firstRow),
                        width: edge(column - columns.lowerBound + 1) - edge(column - columns.lowerBound),
                        height: edge(row - firstRow + 1) - edge(row - firstRow)))
            }
        }
        return (tiles, CGPoint(x: Double(columns.lowerBound) * side - left, y: Double(firstRow) * side - top))
    }

    var body: some View {
        let (tiles, origin) = Self.layout(viewport, maximumZoom: source.maximumZoom)
        ZStack(alignment: .topLeading) {
            ForEach(tiles) { placed in
                // A point under the next one, as a point may end between two pixels.
                MapTileView(tile: placed.tile, source: source, size: CGSize(width: placed.frame.width + 1, height: placed.frame.height + 1))
                    .offset(x: placed.frame.minX, y: placed.frame.minY)
            }
        }
        .offset(x: origin.x, y: origin.y)
        .accessibilityHidden(true)
    }
}

private struct MapTileView: View {
    let tile: MapTile
    let source: MapTileSource
    let size: CGSize
    @State private var loaded: URL?

    var body: some View {
        let url = source.url(of: tile)
        Group {
            if let image = MapTileMemory.shared.image(url) {
                image.resizable().frame(width: size.width, height: size.height)
            } else if let (image, frame) = wider {
                image.resizable().frame(width: frame.width, height: frame.height).offset(x: frame.minX, y: frame.minY)
                    .frame(width: size.width, height: size.height, alignment: .topLeading)
                    .clipped()
            } else {
                Color.clear.frame(width: size.width, height: size.height)
            }
        }
        .task(id: url) {
            guard let url, MapTileMemory.shared.image(url) == nil else { return }
            _ = try? await MapTileMemory.shared.load(url, from: source)
            if !Task.isCancelled { loaded = url }
        }
    }

    /// Part of a tile from further out, until this one is there.
    private var wider: (Image, CGRect)? {
        for levels in 1..<6 where tile.z >= levels {
            guard let image = MapTileMemory.shared.image(source.url(of: tile.ancestor(levels))) else { continue }
            let mask = 1 << levels
            return (image, CGRect(
                x: -Double(tile.x % mask) * size.width, y: -Double(tile.y % mask) * size.height,
                width: size.width * Double(mask), height: size.height * Double(mask)))
        }
        return nil
    }
}
