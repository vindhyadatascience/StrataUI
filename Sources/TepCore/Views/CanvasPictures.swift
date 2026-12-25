// The pictures that a canvas draws besides an app's image files: views as symbols, and images made of data.

import Foundation
#if canImport(Observation)
import Observation
#endif

/// Kept for as long as the canvas is shown. Hosts draw pictures from files.
@MainActor
final class _CanvasPictures {
    static let slot = 95

    struct Picture {
        let file: String
        /// The size of the view.
        let size: CGSize
        /// What the picture shows of the view and around it, for example a shadow.
        let frame: CGRect
    }

    private final class Changes: @unchecked Sendable {
        private let lock = NSLock()
        private var isSet = false
        var hasAny: Bool { lock.withLock { isSet } }
        func add() { lock.withLock { isSet = true } }
    }

    private struct Symbol {
        let view: AnyView
        let environment: EnvironmentValues
        let room: CGSize
        /// To what the view has read.
        let changes: Changes
        let look: Look
        let picture: Picture?
        let kept: CanvasPictureFile?
    }

    /// The widgets of a view. Finding them out takes much less than drawing them.
    private struct Look: Equatable {
        let root: WidgetHandle?
        let widgets: [WidgetHandle: MockBackend.WidgetRecord]

        @MainActor
        init(_ content: AnyView) {
            let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
            reconciler.isMeasurementProbe = true
            reconciler.mount(content)
            reconciler.flushIfNeeded()
            (root, widgets) = (backend.rootHandle, backend.widgets)
            reconciler.unmount()
        }
    }

    /// While the canvas is drawn. Its context can be kept for longer, but then gets no more pictures.
    final class Drawing: @unchecked Sendable {
        private var pictures: _CanvasPictures?
        fileprivate let entries: [_SelectionEntry]
        fileprivate let room: CGSize
        fileprivate let environment: EnvironmentValues

        fileprivate init(_ pictures: _CanvasPictures, _ entries: [_SelectionEntry], _ room: CGSize, _ environment: EnvironmentValues) {
            (self.pictures, self.entries, self.room, self.environment) = (pictures, entries, room, environment)
        }

        /// The first one with the tag, or nil. Drawn for `scale` times its size.
        func symbol(_ id: AnyHashable, scale: Double) -> Picture? {
            guard let pictures else { return nil }
            nonisolated(unsafe) let id = id
            return MainActor.assumeIsolated { pictures.symbol(id, scale, self) }
        }

        func file(of data: Data) -> String? {
            guard let pictures else { return nil }
            return MainActor.assumeIsolated { pictures.file(of: data) }
        }

        @MainActor
        func finish() {
            pictures?.forgetUnused()
            pictures = nil
        }
    }

    private struct Key: Hashable {
        let id: AnyHashable
        /// As a power of two, so that a canvas that grows doesn't draw them anew each time.
        let sharpness: Int
    }

    private var symbols: [Key: Symbol] = [:]
    private var images: [Data: CanvasPictureFile] = [:]
    private var usedSymbols: Set<Key> = [], usedImages: Set<Data> = []
    /// What the last drawing showed: a host may still be reading it.
    private var last: [CanvasPictureFile] = []

    func start(_ symbols: (any View)?, in size: CGSize, _ environment: EnvironmentValues) -> Drawing {
        (usedSymbols, usedImages) = ([], [])
        return Drawing(self, symbols.map { _extractEntries(from: $0) } ?? [], size, environment)
    }

    private func forgetUnused() {
        last = symbols.values.compactMap(\.kept) + images.values
        symbols = symbols.filter { usedSymbols.contains($0.key) }
        images = images.filter { usedImages.contains($0.key) }
    }

    private func file(of data: Data) -> String? {
        usedImages.insert(data)
        if images[data] == nil { images[data] = CanvasPictureFile(data) }
        return images[data]?.path
    }

    private func symbol(_ id: AnyHashable, _ scale: Double, _ drawing: Drawing) -> Picture? {
        guard let entry = drawing.entries.first(where: { $0.tag.map { Self.isSame($0, id) } == true }) else { return nil }
        let sharpness = min(max(Int(log2(max(scale, 1)).rounded(.up)), 0), 3), key = Key(id: id, sharpness: sharpness)
        usedSymbols.insert(key)
        let view = entry.buildView(), environment = drawing.environment
        var known = symbols[key].flatMap { $0.room == drawing.room && $0.environment.isSame(as: environment) ? $0 : nil }
        if let known, !known.changes.hasAny, SameInputs.areSame(known.view, view) { return known.picture }

        let content = AnyView(EnvironmentModifierView(content: view.padding(Self.margin)) { $0 = environment }), changes = Changes()
        let look = withObservationTracking { Look(content) } onChange: { changes.add() }
        if known?.look != look { known = nil }
        let drawn: (Picture, CanvasPictureFile?)?
        if let known {
            drawn = known.picture.map { ($0, known.kept) }
        } else {
            drawn = Self.draw(
                content, in: drawing.room, scale: max(Double(environment.displayScale), Self.displayScale) * pow(2, Double(sharpness))
            )
            if let before = symbols[key]?.kept { last.append(before) }
        }
        symbols[key] = Symbol(
            view: view, environment: environment, room: drawing.room, changes: changes, look: look, picture: drawn?.0, kept: drawn?.1
        )
        return drawn?.0
    }

    /// `3` and `Optional(3)` are the same tag.
    private static func isSame(_ tag: AnyHashable, _ id: AnyHashable) -> Bool {
        func plain(_ value: AnyHashable) -> AnyHashable {
            let mirror = Mirror(reflecting: value.base)
            guard mirror.displayStyle == .optional, let inside = mirror.children.first?.value as? any Hashable else { return value }
            return AnyHashable(inside)
        }
        return tag == id || plain(tag) == plain(id)
    }

    #if os(Android)
    private static let displayScale = 3.0
    #else
    private static let displayScale = 2.0
    #endif

    /// In points: how far around itself a view can draw, for example a shadow.
    private static let margin = 24.0

    private static func draw(_ content: AnyView, in room: CGSize, scale: Double) -> (Picture, CanvasPictureFile?)? {
        guard let draw = _ViewPictures.draw else {
            TepDiagnostics.report("The symbols of a Canvas can't be drawn on this platform yet.")
            return nil
        }
        let proposal = ProposedViewSize(width: room.width + 2 * margin, height: room.height + 2 * margin)
        guard let picture = draw(content, proposal, scale) else { return nil }
        let size = CGSize(width: Double(picture.width) / scale - 2 * margin, height: Double(picture.height) / scale - 2 * margin)
        guard size.width > 0, size.height > 0 else { return nil }
        // Only the part with something in it.
        guard let (part, x, y) = picture.withoutClearEdges(),
              let png = TepRasterImageEncoder.encodePNG(rgba: part.rgba, width: part.width, height: part.height),
              let file = CanvasPictureFile(png)
        else { return (Picture(file: "", size: size, frame: .zero), nil) }
        let frame = CGRect(
            x: Double(x) / scale - margin, y: Double(y) / scale - margin, width: Double(part.width) / scale, height: Double(part.height) / scale
        )
        return (Picture(file: file.path, size: size, frame: frame), file)
    }
}

private extension EnvironmentValues {
    @MainActor
    func isSame(as other: EnvironmentValues) -> Bool { isUnchanged(from: other) || SameInputs.areSame(self, other) }
}

extension _ViewPicture {
    /// With the place of what is left. Nil if all of it is clear.
    func withoutClearEdges() -> (_ViewPicture, x: Int, y: Int)? {
        guard rgba.count >= width * height * 4 else { return nil }
        return rgba.withUnsafeBytes { (pixels: UnsafeRawBufferPointer) in
            var left = width, right = -1, top = height, bottom = -1
            for y in 0..<height {
                let row = y * width * 4
                guard let first = (0..<width).first(where: { pixels[row + $0 * 4 + 3] != 0 }),
                      let last = (0..<width).last(where: { pixels[row + $0 * 4 + 3] != 0 }) else { continue }
                (left, right, top, bottom) = (min(left, first), max(right, last), min(top, y), y)
            }
            guard right >= left else { return nil }
            var part = Data(capacity: (right - left + 1) * (bottom - top + 1) * 4)
            for y in top...bottom { part.append(contentsOf: pixels[((y * width + left) * 4)..<((y * width + right + 1) * 4)]) }
            return (_ViewPicture(rgba: part, width: right - left + 1, height: bottom - top + 1), left, top)
        }
    }
}

/// A file that is there for as long as this is.
final class CanvasPictureFile: Sendable {
    let path: String

    init?(_ data: Data) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-canvas")
        let file = folder.appendingPathComponent("\(UUID().uuidString).\(Self.isSVG(data) ? "svg" : "png")")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file)
        } catch {
            TepDiagnostics.report("A picture for a Canvas can't be written: \(error.localizedDescription)")
            return nil
        }
        path = file.path
    }

    deinit { try? FileManager.default.removeItem(atPath: path) }

    private static func isSVG(_ data: Data) -> Bool {
        data.first == UInt8(ascii: "<")
    }
}
