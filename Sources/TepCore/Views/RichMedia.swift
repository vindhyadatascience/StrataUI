import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Rich cross-platform Image (SF Symbols, named assets, file paths, raw Data)
// and structured-concurrency AsyncImage with pluggable ImageLoader.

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

public struct Image: _BuiltinView, _LabelDescriptorProvider {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated public let source: ImageSource
    nonisolated public let rawData: Data?
    nonisolated public let isResizable: Bool
    nonisolated public let contentMode: ContentMode?

    nonisolated public var systemName: String {
        if case .systemSymbol(let name) = source { return name }
        return ""
    }

    nonisolated public init(systemName: String) {
        self.source = .systemSymbol(systemName)
        self.rawData = nil
        self.isResizable = false
        self.contentMode = nil
    }

    nonisolated public init(_ name: String) {
        self.source = .named(name)
        self.rawData = nil
        self.isResizable = false
        self.contentMode = nil
    }

    nonisolated public init(filePath: String) {
        self.source = .filePath(filePath)
        self.rawData = nil
        self.isResizable = false
        self.contentMode = nil
    }

    nonisolated public init(data: Data) {
        var hash: Int = 5381
        for byte in data.prefix(64) {
            hash = ((hash << 5) &+ hash) &+ Int(byte)
        }
        self.source = .data(byteCount: data.count, checksum: hash)
        self.rawData = data
        self.isResizable = false
        self.contentMode = nil
    }

    nonisolated public init(decorative name: String) {
        self.source = .named(name)
        self.rawData = nil
        self.isResizable = false
        self.contentMode = nil
    }

    #if canImport(CoreGraphics)
    nonisolated public init(decorative cgImage: CGImage, scale: CGFloat, orientation: ImageOrientation = .up) {
        _ = (scale, orientation)
        self.source = .data(byteCount: cgImage.width * cgImage.height * 4, checksum: cgImage.width ^ (cgImage.height << 16))
        self.rawData = nil
        self.isResizable = false
        self.contentMode = nil
    }

    nonisolated public init(_ cgImage: CGImage, scale: CGFloat, orientation: ImageOrientation = .up, label: Text) {
        _ = (scale, orientation, label)
        self.source = .data(byteCount: cgImage.width * cgImage.height * 4, checksum: cgImage.width ^ (cgImage.height << 16))
        self.rawData = nil
        self.isResizable = false
        self.contentMode = nil
    }
    #endif

    nonisolated private init(source: ImageSource, rawData: Data?, isResizable: Bool, contentMode: ContentMode?) {
        self.source = source
        self.rawData = rawData
        self.isResizable = isResizable
        self.contentMode = contentMode
    }

    nonisolated public func resizable() -> Image {
        Image(source: source, rawData: rawData, isResizable: true, contentMode: contentMode)
    }

    nonisolated public func aspectRatio(_ aspectRatio: CGFloat? = nil, contentMode: ContentMode) -> Image {
        _ = aspectRatio
        return Image(source: source, rawData: rawData, isResizable: isResizable, contentMode: contentMode)
    }

    nonisolated public func aspectRatio(_ aspectRatio: CGSize, contentMode: ContentMode) -> Image {
        _ = aspectRatio
        return Image(source: source, rawData: rawData, isResizable: isResizable, contentMode: contentMode)
    }

    nonisolated func _extractLabel() -> _ExtractedLabel {
        _ExtractedLabel(title: "", systemImage: systemName.isEmpty ? nil : systemName)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.imageSource = source
        props.imageData = rawData
        props.imageContentMode = contentMode?.rawValue
        props.isOn = isResizable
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

    public func loadData(from url: URL) async throws -> Data {
        if url.isFileURL {
            return try Data(contentsOf: url)
        }
        #if canImport(FoundationNetworking)
        let (data, response): (Data, URLResponse?) = try await withCheckedThrowingContinuation { continuation in
            let task = URLSession.shared.dataTask(with: url) { data, response, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let data else {
                    continuation.resume(throwing: ImageLoaderError.noData)
                    return
                }
                continuation.resume(returning: (data, response))
            }
            task.resume()
        }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw ImageLoaderError.invalidResponse
        }
        guard !data.isEmpty else { throw ImageLoaderError.noData }
        return data
        #else
        let (data, _) = try await URLSession.shared.data(from: url)
        guard !data.isEmpty else { throw ImageLoaderError.noData }
        return data
        #endif
    }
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
    var loadedURL: URL?
    var phase: AsyncImagePhase = .empty
}

public struct AsyncImage<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let url: URL?
    private let content: @MainActor (AsyncImagePhase) -> Content

    nonisolated public init(
        url: URL?,
        @ViewBuilder content: @escaping @MainActor (AsyncImagePhase) -> Content
    ) {
        self.url = url
        self.content = content
    }

    nonisolated public init<I: View, P: View>(
        url: URL?,
        @ViewBuilder content: @escaping @MainActor (Image) -> I,
        @ViewBuilder placeholder: @escaping @MainActor () -> P
    ) where Content == ConditionalView<I, P> {
        self.url = url
        self.content = { phase in
            if case .success(let image) = phase {
                return .first(content(image))
            } else {
                return .second(placeholder())
            }
        }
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

        if state.loadedURL != url {
            node.activeTask?.cancel()
            state.loadedURL = url
            state.phase = .empty

            if let targetURL = url {
                let loader = environment.imageLoader
                node.activeTask = Task { @MainActor [weak node] in
                    do {
                        let data = try await loader.loadData(from: targetURL)
                        guard !Task.isCancelled else { return }
                        state.phase = .success(Image(data: data))
                        node?.markDirty()
                    } catch {
                        guard !Task.isCancelled else { return }
                        state.phase = .failure(error)
                        node?.markDirty()
                    }
                }
            }
        }

        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content(state.phase),
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}
