import Foundation

extension TepAssetCatalog {
    /// A file of an image, and how many of its pixels are a point.
    struct ImageFile: Equatable, Hashable, Sendable {
        var path: String
        var scale = 1.0

        /// How large it is in points. Read once for each version of the file.
        var size: LayoutSize? {
            let changed = TepAssetCatalog.modified(path)
            let pixels = TepAssetCatalog.sizes.value(for: path, changed: changed) {
                guard let file = FileHandle(forReadingAtPath: path) else { return nil }
                defer { try? file.close() }
                // The size is near the start, after what a camera has written.
                return (try? file.read(upToCount: 256 * 1024)).flatMap { _tepParseImagePixelSize(from: $0) }
                    .map { LayoutSize(width: Double($0.width), height: Double($0.height)) }
            }
            return pixels.map { LayoutSize(width: $0.width / scale, height: $0.height / scale) }
        }
    }

    /// An image of an asset catalog, or a file next to it.
    struct ImageAsset: Equatable, Hashable, Sendable {
        var light: ImageFile
        /// For the dark appearance, if it has another.
        var dark: ImageFile?
        /// Whether only its shape counts, and the foreground style colors it.
        var isTemplate = false
    }

    /// A view asks for its images at each update, so a folder that had one is looked into first:
    /// a search tries many names in each root, and each is a call to the file system.
    nonisolated static func image(named name: String, bundle: Bundle? = nil) -> ImageAsset? {
        let environment = ProcessInfo.processInfo.environment
        let key = [name, bundle?.bundlePath ?? "", environment["TEPUI_ASSETS_DIR"] ?? "", environment["PACKAGE_RESOURCE_BUNDLE_PATH"] ?? ""]
        if let folder = imageFoldersLock.withLock({ imageFolders[key] }), let asset = asset(in: folder) { return asset }
        guard let asset = search(named: name, bundle: bundle) else { return nil }
        if case let folder = (asset.light.path as NSString).deletingLastPathComponent, folder.hasSuffix(".imageset") {
            imageFoldersLock.withLock { imageFolders[key] = folder }
        }
        return asset
    }

    /// The image of an `.imageset` folder, read again when its manifest changes.
    private static func asset(in folder: String) -> ImageAsset? {
        let manifest = "\(folder)/Contents.json"
        guard let changed = modified(manifest) else { return nil }
        return assets.value(for: manifest, changed: changed) { asset(in: folder, manifest: manifest) }
    }

    nonisolated private static func search(named name: String, bundle: Bundle?) -> ImageAsset? {
        let fm = FileManager.default
        if fm.fileExists(atPath: name) { return ImageAsset(light: ImageFile(path: name)) }
        for root in candidateRoots(bundle: bundle) {
            if let asset = asset(in: "\(root)/\(name).imageset") { return asset }
            for ext in ["", ".png", ".jpg", ".jpeg", ".webp", ".svg"] {
                // The sharpest one: it is made smaller where the screen has fewer pixels.
                for scale in ext == "" || ext == ".svg" ? [1] : [3, 2, 1] {
                    let path = "\(root)/\(name)\(scale == 1 ? "" : "@\(scale)x")\(ext)"
                    if fm.fileExists(atPath: path) { return ImageAsset(light: ImageFile(path: path, scale: Double(scale))) }
                }
            }
        }
        return nil
    }

    private static func asset(in folder: String, manifest: String) -> ImageAsset? {
        let fm = FileManager.default
        guard let data = fm.contents(atPath: manifest),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let images = json["images"] as? [[String: Any]] else { return nil }
        #if os(Android)
        let idioms = ["universal", "iphone", "ipad", "mac"]
        #else
        let idioms = ["universal", "mac", "ipad", "iphone"]
        #endif
        /// The best file of those with, or without, the dark appearance.
        func best(isDark: Bool) -> ImageFile? {
            var found: (file: ImageFile, rank: (Int, Int, Double))?
            for image in images {
                guard let name = image["filename"] as? String, !name.isEmpty, fm.fileExists(atPath: "\(folder)/\(name)") else { continue }
                let appearances = (image["appearances"] as? [[String: Any]] ?? []).compactMap { $0["value"] as? String }
                guard isDark ? appearances == ["dark"] : appearances.isEmpty || appearances == ["light"] else { continue }
                let scale = (image["scale"] as? String).flatMap { Double($0.dropLast()) } ?? 1
                // No platform here draws a PDF.
                let rank = (
                    name.lowercased().hasSuffix(".pdf") ? 1 : 0,
                    idioms.firstIndex(of: image["idiom"] as? String ?? "universal") ?? idioms.count, -scale
                )
                if found == nil || rank < found!.rank { found = (ImageFile(path: "\(folder)/\(name)", scale: scale), rank) }
            }
            return found?.file
        }
        let dark = best(isDark: true)
        guard let light = best(isDark: false) ?? dark else { return nil }
        let intent = (json["properties"] as? [String: Any])?["template-rendering-intent"] as? String
        return ImageAsset(light: light, dark: dark == light ? nil : dark, isTemplate: intent == "template")
    }

    fileprivate static func modified(_ path: String) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
    }

    /// What was read from files, until they change.
    private final class FileCache<Value: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var values: [String: (changed: Date?, value: Value?)] = [:]

        func value(for path: String, changed: Date?, make: () -> Value?) -> Value? {
            if let known = lock.withLock({ values[path] }), known.changed == changed { return known.value }
            let value = make()
            lock.withLock { values[path] = (changed, value) }
            return value
        }
    }

    nonisolated(unsafe) private static var imageFolders: [[String]: String] = [:]
    private static let imageFoldersLock = NSLock()
    private static let assets = FileCache<ImageAsset>()
    private static let sizes = FileCache<LayoutSize>()
}

extension Image {
    public typealias Orientation = ImageOrientation

    public enum TemplateRenderingMode: Hashable, Sendable {
        /// Its shape, in the foreground style.
        case template
        case original
    }

    public enum DynamicRange: Hashable, Sendable {
        case standard, constrainedHigh, high
    }

    nonisolated public func renderingMode(_ renderingMode: TemplateRenderingMode?) -> Image {
        var image = self
        image.templateMode = renderingMode
        return image
    }

    /// Images are drawn in the standard range everywhere.
    nonisolated public func allowedDynamicRange(_ range: DynamicRange?) -> Image { self }

    /// The part of a symbol that `variableValue` fills has no counterpart: images are drawn whole.
    nonisolated public init(systemName: String, variableValue: Double?) {
        self.init(systemName: systemName)
    }

    nonisolated public init(_ name: String, variableValue: Double?, bundle: Bundle? = nil) {
        self.init(name, bundle: bundle)
    }

    nonisolated public init(_ name: String, variableValue: Double?, bundle: Bundle? = nil, label: Text) {
        self.init(name, bundle: bundle, label: label)
    }

    nonisolated public init(decorative name: String, variableValue: Double?, bundle: Bundle? = nil) {
        self.init(decorative: name, bundle: bundle)
    }

    /// How large it is without `resizable`, if its file says so and a pixel isn't a point.
    nonisolated var assetSize: LayoutSize? {
        guard let asset, asset.light.scale != 1 else { return nil }
        return asset.light.size
    }
}

extension View {
    /// Images are drawn in the standard range everywhere.
    nonisolated public func allowedDynamicRange(_ range: Image.DynamicRange?) -> some View { self }
}
