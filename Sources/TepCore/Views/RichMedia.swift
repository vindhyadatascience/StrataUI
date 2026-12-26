import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(CoreGraphics)
import CoreGraphics
#else
@_exported import TepCoreGraphics
#endif

// Rich cross-platform Image (SF Symbols, named assets, file paths, raw Data)
// and structured-concurrency AsyncImage with pluggable ImageLoader.

// MARK: - Cross-Platform .xcassets Image & Color Catalog Loader

/// Resolves named images (`*.imageset/Contents.json` or flat files) and named colors
/// (`*.colorset/Contents.json`) from Xcode `.xcassets` catalogs and `Assets/` directories on
/// Linux, Windows, and Android.
public enum TepAssetCatalog {
    public struct AdaptiveColorSet: Equatable, Sendable {
        public let light: ColorValue
        public let dark: ColorValue

        nonisolated public init(light: ColorValue, dark: ColorValue) {
            self.light = light
            self.dark = dark
        }
    }

    static func candidateRoots(bundle: Bundle?) -> [String] {
        var roots: [String] = []
        if let envDir = ProcessInfo.processInfo.environment["TEPUI_ASSETS_DIR"], !envDir.isEmpty {
            roots.append(envDir)
            roots.append("\(envDir)/Assets.xcassets")
        }
        if let bundlePath = ProcessInfo.processInfo.environment["PACKAGE_RESOURCE_BUNDLE_PATH"], !bundlePath.isEmpty {
            roots.append(bundlePath)
            roots.append("\(bundlePath)/Assets.xcassets")
        }
        if let resPath = bundle?.resourcePath, !resPath.isEmpty {
            roots.append(resPath)
            roots.append("\(resPath)/Assets.xcassets")
            roots.append("\(resPath)/Assets")
        }
        // Without a bundle it's the app's own, as on Apple platforms.
        if bundle == nil { roots += Localization.defaultRoots }
        let cwd = FileManager.default.currentDirectoryPath
        roots.append("\(cwd)/Assets.xcassets")
        roots.append("\(cwd)/Assets")
        roots.append(cwd)
        var seen: Set<String> = []
        return (roots + roots.flatMap(catalogFolders(in:))).filter { seen.insert($0).inserted }
    }

    private static let foldersLock = NSLock()
    nonisolated(unsafe) private static var foldersByRoot: [String: [String]] = [:]

    /// The asset catalogs in a folder, whatever their name, and the folders in them that only group
    /// assets: those aren't part of an asset's name, unless they provide a namespace.
    private static func catalogFolders(in root: String) -> [String] {
        if let known = foldersLock.withLock({ foldersByRoot[root] }) { return known }
        let fm = FileManager.default
        func groups(in folder: String) -> [String] {
            ((try? fm.contentsOfDirectory(atPath: folder)) ?? []).sorted().filter { !$0.contains(".") }.flatMap { name -> [String] in
                let path = "\(folder)/\(name)"
                let json = fm.contents(atPath: "\(path)/Contents.json").flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
                let isNamespace = (json?["properties"] as? [String: Any])?["provides-namespace"] as? Bool ?? false
                return isNamespace ? [] : [path] + groups(in: path)
            }
        }
        let catalogs = root.hasSuffix(".xcassets") ? [root]
            : ((try? fm.contentsOfDirectory(atPath: root)) ?? []).sorted().filter { $0.hasSuffix(".xcassets") }.map { "\(root)/\($0)" }
        let folders = catalogs.flatMap { [$0] + groups(in: $0) }
        foldersLock.withLock { foldersByRoot[root] = folders }
        return folders
    }

    /// Resolves a named image (including nested paths like `"header/Truck"`) against `.xcassets`
    /// `.imageset/Contents.json` manifests and flat `Assets/` files.
    nonisolated public static func resolveImagePath(named name: String, bundle: Bundle? = nil) -> String? {
        image(named: name, bundle: bundle)?.light.path
    }

    /// Parses light and dark entries from an Xcode `.colorset/Contents.json` payload.
    nonisolated public static func parseAdaptiveColorSet(data: Data) -> AdaptiveColorSet? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let colors = json["colors"] as? [[String: Any]] else {
            return nil
        }
        var lightColor: ColorValue?
        var darkColor: ColorValue?
        var fallbackColor: ColorValue?

        for entry in colors {
            guard let colorDict = entry["color"] as? [String: Any],
                  let comps = colorDict["components"] as? [String: Any] else {
                continue
            }
            let r = parseComponent(comps["red"]) ?? 0
            let g = parseComponent(comps["green"]) ?? 0
            let b = parseComponent(comps["blue"]) ?? 0
            let a = parseComponent(comps["alpha"]) ?? 1
            let parsed = ColorValue(semantic: .custom, red: r, green: g, blue: b, opacity: a)
            if fallbackColor == nil { fallbackColor = parsed }

            let appearances = entry["appearances"] as? [[String: Any]] ?? []
            let isDark = appearances.contains {
                ($0["appearance"] as? String) == "luminosity" && ($0["value"] as? String) == "dark"
            }
            let isLight = appearances.contains {
                ($0["appearance"] as? String) == "luminosity" && ($0["value"] as? String) == "light"
            }
            if isDark {
                if darkColor == nil { darkColor = parsed }
            } else if isLight || appearances.isEmpty {
                if lightColor == nil { lightColor = parsed }
            }
        }
        guard let resolvedLight = lightColor ?? fallbackColor ?? darkColor else { return nil }
        return AdaptiveColorSet(light: resolvedLight, dark: darkColor ?? resolvedLight)
    }

    /// Resolves light and dark appearances for a named Xcode `.colorset`.
    nonisolated public static func resolveAdaptiveColor(named name: String, bundle: Bundle? = nil) -> AdaptiveColorSet? {
        let fm = FileManager.default
        for root in candidateRoots(bundle: bundle) {
            let manifestPath = "\(root)/\(name).colorset/Contents.json"
            if let data = fm.contents(atPath: manifestPath),
               let parsed = parseAdaptiveColorSet(data: data) {
                return parsed
            }
        }
        return nil
    }

    /// A named color set's light (any-appearance) and dark variants, as an Xcode color set
    /// declares them (`appearances: [{appearance: luminosity, value: dark}]`). Nil when no
    /// catalog has the set; `dark` is nil when the set has a single color.
    nonisolated public static func resolveColorAppearances(
        named name: String, bundle: Bundle? = nil
    ) -> (light: ColorValue, dark: ColorValue?)? {
        let fm = FileManager.default
        for root in candidateRoots(bundle: bundle) {
            guard let data = fm.contents(atPath: "\(root)/\(name).colorset/Contents.json"),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let colors = json["colors"] as? [[String: Any]] else {
                continue
            }
            var light: ColorValue?
            var dark: ColorValue?
            for entry in colors {
                guard let colorDict = entry["color"] as? [String: Any],
                      let comps = colorDict["components"] as? [String: String] else {
                    continue
                }
                let value = ColorValue(
                    semantic: .custom,
                    red: parseComponent(comps["red"]) ?? 0,
                    green: parseComponent(comps["green"]) ?? 0,
                    blue: parseComponent(comps["blue"]) ?? 0,
                    opacity: parseComponent(comps["alpha"]) ?? 1
                )
                let appearances = entry["appearances"] as? [[String: String]] ?? []
                if appearances.isEmpty {
                    light = light ?? value
                } else if appearances.contains(where: { $0["appearance"] == "luminosity" && $0["value"] == "dark" }),
                          !appearances.contains(where: { $0["appearance"] == "contrast" }) {
                    dark = dark ?? value
                }
            }
            if let light { return (light, dark) }
        }
        return nil
    }

    /// Resolves the app's Xcode `AccentColor.colorset` if bundled in the asset catalog.
    nonisolated public static func resolveAccentColor(bundle: Bundle? = nil) -> AdaptiveColorSet? {
        resolveAdaptiveColor(named: "AccentColor", bundle: bundle)
    }

    /// Resolves a named color (including nested paths like `"header/Sky Start"`) from an Xcode
    /// `.colorset/Contents.json` manifest (sRGB / display-P3 float or hex components).
    nonisolated public static func resolveColor(
        named name: String,
        colorScheme: ColorScheme = .light,
        bundle: Bundle? = nil
    ) -> ColorValue? {
        guard let adaptive = resolveAdaptiveColor(named: name, bundle: bundle) else { return nil }
        return colorScheme == .dark ? adaptive.dark : adaptive.light
    }

    private static func parseComponent(_ raw: Any?) -> Double? {
        if let num = raw as? NSNumber {
            let d = num.doubleValue
            return d > 1.0 ? min(1.0, d / 255.0) : max(0.0, d)
        }
        guard let str = raw as? String else { return nil }
        let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("0x") || trimmed.hasPrefix("0X") {
            if let intVal = Int(trimmed.dropFirst(2), radix: 16) {
                return Double(intVal) / 255.0
            }
            return nil
        }
        if let d = Double(trimmed) {
            return d > 1.0 ? min(1.0, d / 255.0) : max(0.0, d)
        }
        return nil
    }
}

// MARK: - ImageSource & ContentMode

public enum ContentMode: String, Equatable, Hashable, Sendable, Codable {
    case fit
    case fill
}

public enum ImageSource: Equatable, Hashable, Sendable, Codable {
    case systemSymbol(String)
    case named(String)
    case filePath(String)
    case url(String)
    case data(byteCount: Int, checksum: Int)
}

// MARK: - Image

// Conforms to View in an extension, as in SwiftUI, so that apps can extend it outside the main actor.
public struct Image: Sendable {
    nonisolated public let source: ImageSource
    /// The encoded image. For a large `CGImage` this encodes it if nothing has yet; showing the
    /// image does that off the main thread where the host allows (`_reconcile`).
    nonisolated public var rawData: Data? {
        if let storedData { return storedData }
        return largeCGImage.flatMap { _tepEncodeCGImageToPNG($0) }
    }
    nonisolated private let storedData: Data?
    /// The `CGImage` shown, when it is too large to encode while a body builds the view.
    nonisolated private var largeCGImage: CGImage? = nil
    /// The most pixels encoded in place: a few milliseconds' work.
    nonisolated static let inPlaceEncodingPixelLimit = 256 * 256
    nonisolated public private(set) var isResizable: Bool
    nonisolated public internal(set) var contentMode: ContentMode?
    /// Which parts of it stretch or repeat, if not all of it stretches.
    nonisolated var resizing: ImageResizing? = nil
    /// The files it has in the app's resources.
    nonisolated var asset: TepAssetCatalog.ImageAsset? = nil
    nonisolated var templateMode: TemplateRenderingMode? = nil
    /// If the app draws it.
    nonisolated private(set) var drawing: Drawing? = nil
    nonisolated public let accessibilityLabelText: String?
    nonisolated public let isDecorative: Bool
    nonisolated public var explicitAspectRatio: Double? = nil
    /// Pixels per point of `rawData` (`Image(data:scale:)`, `Image(cgImage, scale:)`): a 3x
    /// raster is drawn at a third of its pixel size, as on Apple platforms.
    nonisolated public var dataScale: Double = 1.0
    /// Sampling quality for raster images (`Image.interpolation(_:)` or `CGImage.shouldInterpolate`).
    nonisolated public var imageInterpolation: Interpolation? = nil

    nonisolated public var systemName: String {
        if case .systemSymbol(let name) = source { return name }
        return ""
    }

    nonisolated public init(systemName: String) {
        self.source = .systemSymbol(systemName)
        self.storedData = nil
        self.isResizable = false
        self.contentMode = nil
        self.accessibilityLabelText = nil
        self.isDecorative = false
    }

    nonisolated public init(_ name: String, bundle: Bundle? = nil) {
        self.asset = TepAssetCatalog.image(named: name, bundle: bundle)
        self.source = asset.map { .filePath($0.light.path) } ?? .named(name)
        self.storedData = nil
        self.isResizable = false
        self.contentMode = nil
        self.accessibilityLabelText = nil
        self.isDecorative = false
    }

    /// Creates an `Image` from an Xcode 15+ asset-catalog `ImageResource` symbol (e.g. `Image(.heroBanner)`).
    nonisolated public init(_ resource: ImageResource) {
        self.init(resource.name, bundle: resource.bundle)
    }

    nonisolated public init(_ name: String, bundle: Bundle? = nil, label: Text) {
        self.asset = TepAssetCatalog.image(named: name, bundle: bundle)
        self.source = asset.map { .filePath($0.light.path) } ?? .named(name)
        self.storedData = nil
        self.isResizable = false
        self.contentMode = nil
        self.accessibilityLabelText = label.content
        self.isDecorative = false
    }

    nonisolated public init(filePath: String) {
        self.source = .filePath(filePath)
        self.storedData = nil
        self.isResizable = false
        self.contentMode = nil
        self.accessibilityLabelText = nil
        self.isDecorative = false
    }

    nonisolated private static func dataChecksum(_ data: Data) -> Int {
        let count = data.count
        var hash: Int = 5381 ^ count
        guard count > 0 else { return hash }
        let strideStep = max(1, count / 512)
        data.withUnsafeBytes { rawBuf in
            guard let base = rawBuf.bindMemory(to: UInt8.self).baseAddress else { return }
            var index = 0
            while index < count {
                hash = ((hash << 5) &+ hash) &+ Int(base[index])
                index += strideStep
            }
            // Always mix in the final byte so tail changes are never missed.
            hash = ((hash << 5) &+ hash) &+ Int(base[count - 1])
        }
        return hash
    }

    nonisolated public init(data: Data, scale: CGFloat = 1.0, label: Text? = nil) {
        self.dataScale = Double(scale)
        self.source = .data(byteCount: data.count, checksum: Self.dataChecksum(data))
        self.storedData = data
        self.isResizable = false
        self.contentMode = nil
        self.accessibilityLabelText = label?.content
        self.isDecorative = label == nil
    }

    /// Creates a cross-platform `Image` from an in-memory RGBA8888 pixel buffer (`width * height * 4` bytes).
    /// Encodes to standard PNG via `TepRasterImageEncoder` on Android, Windows, and Linux (and uses
    /// zero-copy `CGImage` on Apple via `TepUI`).
    nonisolated public init(
        rgba: Data,
        width: Int,
        height: Int,
        premultiplied: Bool = false,
        scale: CGFloat = 1.0,
        label: Text? = nil
    ) {
        let png = TepRasterImageEncoder.encodePNG(
            rgba: rgba,
            width: width,
            height: height,
            premultiplied: premultiplied
        ) ?? Data()
        self.init(data: png, scale: scale, label: label)
    }

    /// Creates a decorative cross-platform `Image` from an in-memory RGBA8888 pixel buffer.
    nonisolated public init(
        decorativeRGBA rgba: Data,
        width: Int,
        height: Int,
        premultiplied: Bool = false,
        scale: CGFloat = 1.0
    ) {
        self.init(
            rgba: rgba,
            width: width,
            height: height,
            premultiplied: premultiplied,
            scale: scale,
            label: nil
        )
    }

    nonisolated public init(decorative name: String, bundle: Bundle? = nil) {
        self.asset = TepAssetCatalog.image(named: name, bundle: bundle)
        self.source = asset.map { .filePath($0.light.path) } ?? .named(name)
        self.storedData = nil
        self.isResizable = false
        self.contentMode = nil
        self.accessibilityLabelText = nil
        self.isDecorative = true
    }

    #if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(CoreGraphics)
    nonisolated public init(decorative cgImage: CGImage, scale: CGFloat, orientation: ImageOrientation = .up) {
        _ = (scale, orientation)
        self.source = .data(byteCount: cgImage.width * cgImage.height * 4, checksum: cgImage.width ^ (cgImage.height << 16))
        self.storedData = nil
        self.isResizable = false
        self.contentMode = nil
        self.accessibilityLabelText = nil
        self.isDecorative = true
    }

    nonisolated public init(_ cgImage: CGImage, scale: CGFloat, orientation: ImageOrientation = .up, label: Text) {
        _ = (scale, orientation)
        self.source = .data(byteCount: cgImage.width * cgImage.height * 4, checksum: cgImage.width ^ (cgImage.height << 16))
        self.storedData = nil
        self.isResizable = false
        self.contentMode = nil
        self.accessibilityLabelText = label.content
        self.isDecorative = false
    }
    #else
    // The PNG is made once per CGImage (`encodingCache`), not each time a body builds the view.
    nonisolated public init(decorative cgImage: CGImage, scale: CGFloat, orientation: ImageOrientation = .up) {
        _ = orientation
        self.init(encoding: cgImage, scale: scale, label: nil)
        if !cgImage.shouldInterpolate {
            self.imageInterpolation = Image.Interpolation.none
        }
    }

    nonisolated private init(encoding cgImage: CGImage, scale: CGFloat, label: Text?) {
        guard cgImage.width * cgImage.height > Self.inPlaceEncodingPixelLimit else {
            self.init(data: _tepEncodeCGImageToPNG(cgImage) ?? Data(), scale: scale, label: label)
            return
        }
        self.init(
            source: .data(byteCount: cgImage.rgbaData.count, checksum: Self.dataChecksum(cgImage.rgbaData)),
            storedData: nil,
            largeCGImage: cgImage,
            isResizable: false,
            contentMode: nil,
            accessibilityLabelText: label?.content,
            isDecorative: label == nil
        )
        self.dataScale = Double(scale)
    }

    nonisolated public init(_ cgImage: CGImage, scale: CGFloat, orientation: ImageOrientation = .up, label: Text) {
        _ = orientation
        self.init(encoding: cgImage, scale: scale, label: label)
        if !cgImage.shouldInterpolate {
            self.imageInterpolation = Image.Interpolation.none
        }
    }
    #endif

    nonisolated private init(
        source: ImageSource,
        storedData: Data?,
        largeCGImage: CGImage?,
        isResizable: Bool,
        contentMode: ContentMode?,
        accessibilityLabelText: String?,
        isDecorative: Bool,
        explicitAspectRatio: Double? = nil,
        dataScale: Double = 1.0,
        imageInterpolation: Interpolation? = nil
    ) {
        self.source = source
        self.storedData = storedData
        self.largeCGImage = largeCGImage
        self.isResizable = isResizable
        self.contentMode = contentMode
        self.accessibilityLabelText = accessibilityLabelText
        self.isDecorative = isDecorative
        self.explicitAspectRatio = explicitAspectRatio
        self.dataScale = dataScale
        self.imageInterpolation = imageInterpolation
    }

    nonisolated init(drawing: Drawing, label: Text?) {
        self.init(
            source: .named(""), storedData: nil, largeCGImage: nil, isResizable: false, contentMode: nil,
            accessibilityLabelText: label?.content, isDecorative: label == nil
        )
        self.drawing = drawing
    }

    public enum Interpolation: String, Equatable, Hashable, Sendable {
        case none
        case low
        case medium
        case high
    }

    public enum ResizingMode: Hashable, Sendable {
        case tile
        case stretch
    }

    /// The parts within `capInsets` keep their size, and the middle fills the rest.
    nonisolated public func resizable(capInsets: EdgeInsets = EdgeInsets(), resizingMode: ResizingMode = .stretch) -> Image {
        var image = self
        image.isResizable = true
        image.resizing = capInsets == EdgeInsets() && resizingMode == .stretch ? nil : ImageResizing(
            top: Double(capInsets.top), leading: Double(capInsets.leading), bottom: Double(capInsets.bottom),
            trailing: Double(capInsets.trailing), isTiled: resizingMode == .tile
        )
        return image
    }

    nonisolated public func interpolation(_ interpolation: Interpolation) -> Image {
        var image = self
        image.imageInterpolation = interpolation
        return image
    }

    nonisolated public func antialiased(_ isAntialiased: Bool) -> Image {
        _ = isAntialiased
        return self
    }

    nonisolated public func aspectRatio(_ aspectRatio: CGFloat? = nil, contentMode: ContentMode) -> Image {
        var image = self
        image.contentMode = contentMode
        if let aspectRatio, aspectRatio > 0 { image.explicitAspectRatio = Double(aspectRatio) }
        return image
    }

    nonisolated public func aspectRatio(_ aspectRatio: CGSize, contentMode: ContentMode) -> Image {
        self.aspectRatio(aspectRatio.width > 0 && aspectRatio.height > 0 ? aspectRatio.width / aspectRatio.height : nil, contentMode: contentMode)
    }
}

/// How an image fills a size that isn't its own.
public struct ImageResizing: Equatable, Hashable, Sendable, Codable {
    /// How much of the image, in points, keeps its size at each edge.
    public var top = 0.0, leading = 0.0, bottom = 0.0, trailing = 0.0
    /// Whether the rest repeats, from the top leading corner, and doesn't stretch.
    public var isTiled = false
    /// The part of the image that is used, in parts of its size. Each point of it is where it would be if all of
    /// the image were used.
    public var x = 0.0, y = 0.0, width = 1.0, height = 1.0
    /// How large the image is drawn.
    public var scale = 1.0

    public init(
        top: Double = 0, leading: Double = 0, bottom: Double = 0, trailing: Double = 0, isTiled: Bool = false,
        x: Double = 0, y: Double = 0, width: Double = 1, height: Double = 1, scale: Double = 1
    ) {
        (self.top, self.leading, self.bottom, self.trailing) = (top, leading, bottom, trailing)
        self.isTiled = isTiled
        (self.x, self.y, self.width, self.height) = (x, y, width, height)
        self.scale = scale
    }
}

/// Fills a shape with copies of an image.
public struct ImagePaint: ShapeStyle, _ViewPaintingStyle {
    public var image: Image
    /// The part of the image that repeats, in parts of its size.
    public var sourceRect: CGRect
    public var scale: CGFloat

    nonisolated public init(image: Image, sourceRect: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1), scale: CGFloat = 1) {
        self.image = image
        self.sourceRect = sourceRect
        self.scale = scale
    }

    nonisolated public var resolvedColorValue: ColorValue? { nil }

    var painting: AnyView? {
        var image = image.resizable(resizingMode: .tile)
        image.contentMode = nil
        image.resizing = ImageResizing(
            isTiled: true, x: Double(sourceRect.minX), y: Double(sourceRect.minY),
            width: Double(sourceRect.width), height: Double(sourceRect.height), scale: Double(scale)
        )
        return AnyView(image.frame(maxWidth: .infinity, maxHeight: .infinity))
    }
}

extension ShapeStyle where Self == ImagePaint {
    nonisolated public static func image(
        _ image: Image, sourceRect: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1), scale: CGFloat = 1
    ) -> ImagePaint {
        ImagePaint(image: image, sourceRect: sourceRect, scale: scale)
    }
}

extension Image: _BuiltinView, _LabelDescriptorProvider {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated func _extractLabel() -> _ExtractedLabel {
        _ExtractedLabel(title: "", systemImage: systemName.isEmpty ? nil : systemName)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if let drawing {
            return _reconcile(drawing, into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
        }
        if case .systemSymbol = source, !environment.symbolEffects.isEmpty || environment.symbolReplacement != nil {
            return _reconcileWithEffects(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
        }
        var props = WidgetProperties()
        // The file for the appearance.
        let file = asset.map { environment.colorScheme == .dark ? $0.dark ?? $0.light : $0.light }
        let source = file.map { ImageSource.filePath($0.path) } ?? source
        props.imageSource = source
        if let file, file.scale != 1, let size = file.size { (props.imagePointWidth, props.imagePointHeight) = (size.width, size.height) }
        if case .systemSymbol = source {} else if templateMode.map({ $0 == .template }) ?? (asset?.isTemplate == true) {
            props.isTemplateImage = true
            #if os(Windows)
            _hasNoEffectYet("renderingMode")
            #endif
        }
        if let largeCGImage {
            // Its size is known now, so nothing moves when the encoded image arrives.
            switch reconciler.backend.largeImageData {
            case .immediately: props.imageData = rawData
            case .later: props.imageData = Self.encodedData(of: largeCGImage, for: node)
            case .never: break
            }
            if dataScale > 0 {
                props.imagePointWidth = Double(largeCGImage.width) / dataScale
                props.imagePointHeight = Double(largeCGImage.height) / dataScale
            }
            node.reevaluateSelf = { [weak reconciler, weak node] in
                guard let reconciler, let node else { return }
                self._reconcile(into: node, reconciler: reconciler, environment: node.environment, modifiers: modifiers)
            }
        } else {
            props.imageData = storedData
            node.reevaluateSelf = nil
        }
        if let rawData = storedData, dataScale > 0, dataScale != 1, let pixels = _tepParseImagePixelSize(from: rawData) {
            props.imagePointWidth = Double(pixels.width) / dataScale
            props.imagePointHeight = Double(pixels.height) / dataScale
        }
        props.imageContentMode = contentMode?.rawValue
        props.imageInterpolation = imageInterpolation?.rawValue
        props.imageResizing = resizing
        #if os(Windows)
        if resizing != nil { _hasNoEffectYet("resizable(capInsets:resizingMode:)") }
        #endif
        if let explicitAspectRatio {
            props.aspectRatio = explicitAspectRatio
        }
        if let contentMode {
            props.aspectRatioContentMode = contentMode == .fill ? "fill" : "fit"
        }
        props.isOn = isResizable
        if let accessibilityLabelText {
            props.accessibilityLabel = accessibilityLabelText
        }
        if isDecorative {
            props.accessibilityHidden = true
        }
        if case .systemSymbol(let name) = source {
            props.systemImage = name
        } else if case .filePath(let path) = source {
            props.urlString = path
        } else if case .url(let urlString) = source {
            props.urlString = urlString
        } else if case .named(let name) = source {
            props.title = name
        }
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .image, properties: props)
        )
    }
}

extension Image {
    /// The image's encoded form if it has been made. If not, makes it off the main thread, then
    /// has `node` show it.
    @MainActor
    fileprivate static func encodedData(of cgImage: CGImage, for node: ViewNode) -> Data? {
        #if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(CoreGraphics)
        return _tepEncodeCGImageToPNG(cgImage)
        #else
        if let cached = cgImage.encodingCache.cachedPNG { return cached }
        let state = node.stateBackings[_ImageEncodingState.slot] as? _ImageEncodingState ?? _ImageEncodingState()
        node.stateBackings[_ImageEncodingState.slot] = state
        guard state.encoding !== cgImage else { return nil }
        state.encoding = cgImage
        Task { @MainActor [weak node, weak state] in
            await Task.detached(priority: .userInitiated) { _ = _tepEncodeCGImageToPNG(cgImage) }.value
            // The view may have moved on to another image meanwhile, or the encoding failed.
            guard let node, let state, state.encoding === cgImage else { return }
            guard cgImage.encodingCache.cachedPNG != nil else { return }
            state.encoding = nil
            node.markDirty()
        }
        return nil
        #endif
    }
}

/// The large image a node is waiting to show.
@MainActor
final class _ImageEncodingState {
    static let slot = 96
    var encoding: CGImage?
}

// MARK: - Zero-Dependency Pure-Swift RGBA8888 -> PNG Encoder

/// Encodes raw RGBA8888 pixel buffers into valid standard PNG `Data` with zero native library
/// dependencies (PNG row filters + `TepDeflate` + IEEE CRC32), enabling identical
/// in-memory raster rendering across Android (`BitmapFactory`), WinUI 3 (`BitmapImage`),
/// and GTK4 (`gdk_texture_new_from_bytes`).
public enum TepRasterImageEncoder {
    private static let crc32Table: [UInt32] = {
        (0..<256).map { n -> UInt32 in
            var c = UInt32(n)
            for _ in 0..<8 {
                c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1)
            }
            return c
        }
    }()

    nonisolated private static func crc32(_ bytes: [UInt8]) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for b in bytes {
            crc = crc32Table[Int((crc ^ UInt32(b)) & 0xFF)] ^ (crc >> 8)
        }
        return crc ^ 0xFFFF_FFFF
    }

    nonisolated private static func appendBE32(_ value: UInt32, to out: inout [UInt8]) {
        out.append(UInt8((value >> 24) & 0xFF))
        out.append(UInt8((value >> 16) & 0xFF))
        out.append(UInt8((value >> 8) & 0xFF))
        out.append(UInt8(value & 0xFF))
    }

    nonisolated private static func appendChunk(type: [UInt8], payload: [UInt8], to out: inout [UInt8]) {
        appendBE32(UInt32(payload.count), to: &out)
        var typeAndPayload = [UInt8]()
        typeAndPayload.reserveCapacity(4 + payload.count)
        typeAndPayload.append(contentsOf: type)
        typeAndPayload.append(contentsOf: payload)
        out.append(contentsOf: typeAndPayload)
        appendBE32(crc32(typeAndPayload), to: &out)
    }

    /// Copies a row of pixels, dividing premultiplied colors by their alpha.
    nonisolated private static func straightenRow(
        _ row: UnsafePointer<UInt8>, width: Int, premultiplied: Bool, into out: UnsafeMutablePointer<UInt8>
    ) {
        memcpy(out, row, width * 4)
        guard premultiplied else { return }
        var i = 0
        while i < width * 4 {
            let alpha = Int(row[i + 3])
            if alpha != 0, alpha != 255 {
                let half = alpha / 2
                out[i] = UInt8(min(255, (Int(row[i]) * 255 + half) / alpha))
                out[i + 1] = UInt8(min(255, (Int(row[i + 1]) * 255 + half) / alpha))
                out[i + 2] = UInt8(min(255, (Int(row[i + 2]) * 255 + half) / alpha))
            }
            i += 4
        }
    }

    /// Writes a PNG scanline: its filter type (0 None, 1 Sub, 2 Up), then the filtered row.
    nonisolated private static func filterRow(
        _ row: UnsafePointer<UInt8>, above: UnsafePointer<UInt8>, count: Int, into line: UnsafeMutablePointer<UInt8>
    ) {
        // The size of a residual as a signed byte.
        func size(_ residual: UInt8) -> Int { Int(min(residual, 0 &- residual)) }
        var none = 0, sub = 0, up = 0
        var i = 0
        while i < count {
            let value = row[i]
            none &+= size(value)
            sub &+= size(value &- (i >= 4 ? row[i - 4] : 0))
            up &+= size(value &- above[i])
            i += 1
        }
        let filter: UInt8 = up <= sub && up <= none ? 2 : sub <= none ? 1 : 0
        line[0] = filter
        let out = line + 1
        i = 0
        switch filter {
        case 2:
            while i < count { out[i] = row[i] &- above[i]; i += 1 }
        case 1:
            while i < count { out[i] = row[i] &- (i >= 4 ? row[i - 4] : 0); i += 1 }
        default:
            memcpy(out, row, count)
        }
    }

    /// Encodes `width * height * 4` RGBA8888 bytes into a valid PNG `Data`.
    /// Returns `nil` if dimensions are non-positive or `rgba.count < width * height * 4`.
    nonisolated public static func encodePNG(
        rgba: Data,
        width: Int,
        height: Int,
        premultiplied: Bool = false
    ) -> Data? {
        guard width > 0, height > 0 else { return nil }
        let rowBytes = width * 4
        let expectedBytes = rowBytes * height
        guard rgba.count >= expectedBytes else { return nil }

        // Each row is a filter type and its filtered bytes. UI rasters are mostly rows equal to the
        // one above, which are all zeros under the Up filter; other rows take whichever of None,
        // Sub and Up leaves the smallest residuals.
        let stride = rowBytes + 1
        var raw = [UInt8](repeating: 0, count: height * stride)
        var prior = [UInt8](repeating: 0, count: rowBytes)
        var current = [UInt8](repeating: 0, count: rowBytes)
        rgba.withUnsafeBytes { source in
            raw.withUnsafeMutableBufferPointer { out in
                for y in 0..<height {
                    let row = source.baseAddress! + y * rowBytes
                    let line = out.baseAddress! + y * stride
                    if y > 0, memcmp(row, row - rowBytes, rowBytes) == 0 {
                        line[0] = 2
                        continue
                    }
                    current.withUnsafeMutableBufferPointer { current in
                        prior.withUnsafeMutableBufferPointer { prior in
                            straightenRow(row.assumingMemoryBound(to: UInt8.self), width: width, premultiplied: premultiplied, into: current.baseAddress!)
                            filterRow(current.baseAddress!, above: prior.baseAddress!, count: rowBytes, into: line)
                        }
                    }
                    swap(&prior, &current)
                }
            }
        }

        let zlib = TepDeflate.zlib(raw)

        // Assemble final PNG file: signature + IHDR + IDAT + IEND.
        var png = [UInt8]()
        png.reserveCapacity(8 + 25 + 12 + zlib.count + 12)
        png.append(contentsOf: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])

        var ihdr = [UInt8]()
        ihdr.reserveCapacity(13)
        appendBE32(UInt32(width), to: &ihdr)
        appendBE32(UInt32(height), to: &ihdr)
        ihdr.append(8) // bit depth: 8
        ihdr.append(6) // color type: RGBA
        ihdr.append(0) // compression: deflate
        ihdr.append(0) // filter: standard
        ihdr.append(0) // interlace: none
        appendChunk(type: [0x49, 0x48, 0x44, 0x52], payload: ihdr, to: &png) // IHDR
        appendChunk(type: [0x49, 0x44, 0x41, 0x54], payload: zlib, to: &png) // IDAT
        appendChunk(type: [0x49, 0x45, 0x4E, 0x44], payload: [], to: &png)   // IEND
        return Data(png)
    }
}

// MARK: - Pluggable ImageLoader & AsyncImage

public enum ImageLoaderError: Error, Equatable, Sendable {
    case invalidResponse
    case noData
}

public protocol ImageLoader: Sendable {
    func loadData(from url: URL) async throws -> Data
}

public struct DefaultURLImageLoader: ImageLoader {
    nonisolated public init() {}

    public func loadData(from url: URL) async throws -> Data { try await loadData(for: URLRequest(url: url), in: .shared) }

    /// Answers are kept as the server says and the request allows, in the session's cache.
    func loadData(for request: URLRequest, in session: URLSession) async throws -> Data {
        if let url = request.url, url.isFileURL { return try Data(contentsOf: url) }
        let (data, response): (Data?, URLResponse?) = try await withCheckedThrowingContinuation { continuation in
            session.dataTask(with: request) { data, response, error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume(returning: (data, response)) }
            }
            .resume()
        }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) { throw ImageLoaderError.invalidResponse }
        guard let data, !data.isEmpty else { throw ImageLoaderError.noData }
        return data
    }
}

private struct ImageSessionKey: EnvironmentKey { static var defaultValue: URLSession { .shared } }

extension EnvironmentValues {
    var asyncImageURLSession: URLSession {
        get { self[ImageSessionKey.self] }
        set { self[ImageSessionKey.self] = newValue }
    }
}

extension View {
    /// The session, and with it the cache, that `AsyncImage`s in this view load with.
    public func asyncImageURLSession(_ urlSession: URLSession) -> some View { environment(\.asyncImageURLSession, urlSession) }
}

private struct ImageLoaderKey: EnvironmentKey {
    static var defaultValue: any ImageLoader { DefaultURLImageLoader() }
}

public extension EnvironmentValues {
    var imageLoader: any ImageLoader {
        get { self[ImageLoaderKey.self] }
        set { self[ImageLoaderKey.self] = newValue }
    }
}

@MainActor
public enum AsyncImagePhase {
    case empty
    case success(Image)
    case failure(any Error)

    public var image: Image? {
        if case .success(let img) = self { return img }
        return nil
    }

    public var error: (any Error)? {
        if case .failure(let err) = self { return err }
        return nil
    }
}

@MainActor
private final class AsyncImageState {
    var loaded: URLRequest?
    var phase: AsyncImagePhase = .empty
}

public struct AsyncImage<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private let request: URLRequest?
    private let scale: CGFloat
    private let transaction: Transaction
    private let content: @MainActor (AsyncImagePhase) -> Content

    public var url: URL? { request?.url }

    nonisolated public init(
        request: URLRequest?, scale: CGFloat = 1, transaction: Transaction = Transaction(),
        @ViewBuilder content: @escaping @MainActor (AsyncImagePhase) -> Content
    ) {
        self.request = request
        self.scale = scale
        self.transaction = transaction
        self.content = content
    }

    nonisolated public init(
        url: URL?, scale: CGFloat = 1, transaction: Transaction = Transaction(),
        @ViewBuilder content: @escaping @MainActor (AsyncImagePhase) -> Content
    ) {
        self.init(request: url.map { URLRequest(url: $0) }, scale: scale, transaction: transaction, content: content)
    }

    nonisolated public init<I: View, P: View>(
        request: URLRequest?, scale: CGFloat = 1,
        @ViewBuilder content: @escaping @MainActor (Image) -> I,
        @ViewBuilder placeholder: @escaping @MainActor () -> P
    ) where Content == ConditionalView<I, P> {
        self.request = request
        self.scale = scale
        transaction = Transaction()
        self.content = { phase in phase.image.map { .first(content($0)) } ?? .second(placeholder()) }
    }

    nonisolated public init<I: View, P: View>(
        url: URL?, scale: CGFloat = 1,
        @ViewBuilder content: @escaping @MainActor (Image) -> I,
        @ViewBuilder placeholder: @escaping @MainActor () -> P
    ) where Content == ConditionalView<I, P> {
        self.init(request: url.map { URLRequest(url: $0) }, scale: scale, content: content, placeholder: placeholder)
    }

    /// Empty until the image is there.
    nonisolated public init(url: URL?, scale: CGFloat = 1) where Content == ConditionalView<Image, Color> {
        self.init(url: url, scale: scale) { $0 } placeholder: { Color.clear }
    }

    nonisolated public init(request: URLRequest, scale: CGFloat = 1) where Content == ConditionalView<Image, Color> {
        self.init(request: request, scale: scale) { $0 } placeholder: { Color.clear }
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let state: AsyncImageState
        if let existing = node.stateBackings[0] as? AsyncImageState {
            state = existing
        } else {
            let created = AsyncImageState()
            node.stateBackings[0] = created
            state = created
        }

        if state.loaded != request {
            node.activeTask?.cancel()
            state.loaded = request
            state.phase = .empty

            if let request, let url = request.url {
                let loader = environment.imageLoader, session = environment.asyncImageURLSession
                node.activeTask = Task { @MainActor [weak node, scale, transaction] in
                    let phase: AsyncImagePhase
                    do {
                        let data = if let loader = loader as? DefaultURLImageLoader {
                            try await loader.loadData(for: request, in: session)
                        } else {
                            try await loader.loadData(from: url)
                        }
                        phase = .success(Image(data: data, scale: scale))
                    } catch {
                        phase = .failure(error)
                    }
                    guard !Task.isCancelled else { return }
                    state.phase = phase
                    withTransaction(transaction) { node?.markDirty() }
                }
            }
        }

        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: reconciler.tracked(node) { content(state.phase) },
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}
