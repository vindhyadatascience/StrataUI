import Foundation
import Observation
#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#else
import TepUniformTypeIdentifiers
#endif

// Cross-platform native `VideoPlayer` (backed by AVKit on Apple, MediaPlayerElement on WinUI 3,
// android.widget.VideoView on Android, and GtkVideo on Linux GTK4) and `PhotosPicker` /
// `PhotosPickerItem` (backed by PhotosUI on Apple and native file/media pickers on non-Apple).

// MARK: - AVPlayerItem & @Observable AVPlayer (Cross-Platform Core)

public final class TepAVPlayerItem: Equatable, Hashable, @unchecked Sendable {
    public let url: URL

    nonisolated public init(url: URL) {
        self.url = url
    }

    nonisolated public static func == (lhs: TepAVPlayerItem, rhs: TepAVPlayerItem) -> Bool {
        lhs.url == rhs.url
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(url)
    }
}

@Observable
@MainActor
public final class TepAVPlayer {
    public var currentItem: TepAVPlayerItem?
    public var isPlaying: Bool = false
    public var rate: Float = 0.0
    public var volume: Float = 1.0
    public var isMuted: Bool = false
    public var currentTimeSeconds: Double = 0.0

    public init() {}

    public init(url: URL) {
        self.currentItem = TepAVPlayerItem(url: url)
    }

    public init(playerItem: TepAVPlayerItem?) {
        self.currentItem = playerItem
    }

    public func play() {
        isPlaying = true
        if rate == 0 { rate = 1.0 }
    }

    public func pause() {
        isPlaying = false
        rate = 0.0
    }

    public func replaceCurrentItem(with item: TepAVPlayerItem?) {
        currentItem = item
        currentTimeSeconds = 0.0
    }

    public func seek(to seconds: Double) {
        currentTimeSeconds = max(0.0, seconds)
    }
}

// MARK: - VideoPlayer View

public struct TepVideoPlayer<VideoOverlay: View>: View {
    public let player: TepAVPlayer?
    private let videoOverlay: VideoOverlay

    public init(player: TepAVPlayer?) where VideoOverlay == EmptyView {
        self.player = player
        self.videoOverlay = EmptyView()
    }

    public init(
        player: TepAVPlayer?,
        @ViewBuilder videoOverlay: () -> VideoOverlay
    ) {
        self.player = player
        self.videoOverlay = videoOverlay()
    }

    public var body: some View {
        let urlString = player?.currentItem?.url.absoluteString
        let isPlaying = player?.isPlaying ?? false
        let volume = Double(player?.isMuted == true ? 0 : (player?.volume ?? 1.0))
        _VideoPlayerLeaf(
            urlString: urlString,
            isPlaying: isPlaying,
            volume: volume,
            overlay: videoOverlay
        )
    }
}

struct _VideoPlayerLeaf<Overlay: View>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let urlString: String?
    let isPlaying: Bool
    let volume: Double
    let overlay: Overlay

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.urlString = urlString
        props.isOn = isPlaying
        props.doubleValue = volume
        modifiers.applying(to: &props, environment: environment)

        let handle = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .videoPlayer, properties: props)
        )
        if Overlay.self != EmptyView.self {
            let childID = node.identity.appending(.slot(0))
            let childNode = reconciler.reconcile(
                view: overlay,
                existing: node.childrenByIdentity[childID],
                identity: childID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            reconciler.replaceChildren(of: node, with: [childNode])
            reconciler.backend.setChildren(childNode.collectWidgetHandles(), of: handle)
        } else {
            reconciler.replaceChildren(of: node, with: [])
        }
    }
}

// MARK: - PhotosPickerFilter & PhotosPickerItem

public struct TepPhotosPickerFilter: Equatable, Hashable, Sendable {
    public indirect enum Kind: Equatable, Hashable, Sendable {
        case images
        case videos
        case livePhotos
        case screenshots
        case any([TepPhotosPickerFilter])
        case not(TepPhotosPickerFilter)
    }

    public let kind: Kind

    nonisolated public init(_ kind: Kind) {
        self.kind = kind
    }

    public static let images = TepPhotosPickerFilter(.images)
    public static let videos = TepPhotosPickerFilter(.videos)
    public static let livePhotos = TepPhotosPickerFilter(.livePhotos)
    public static let screenshots = TepPhotosPickerFilter(.screenshots)
    public static let burst = TepPhotosPickerFilter(.images)
    public static let panoramas = TepPhotosPickerFilter(.images)
    public static let cinematicVideos = TepPhotosPickerFilter(.videos)
    public static let slomoVideos = TepPhotosPickerFilter(.videos)
    public static let depthEffectPhotos = TepPhotosPickerFilter(.images)

    nonisolated public static func any(of subfilters: [TepPhotosPickerFilter]) -> TepPhotosPickerFilter {
        TepPhotosPickerFilter(.any(subfilters))
    }

    nonisolated public static func not(_ subfilter: TepPhotosPickerFilter) -> TepPhotosPickerFilter {
        TepPhotosPickerFilter(.not(subfilter))
    }

    nonisolated public var allowedContentTypes: [UTType] {
        switch kind {
        case .images, .livePhotos, .screenshots:
            return [.image, .png, .jpeg, .gif]
        case .videos:
            return [.movie, .mpeg4Movie]
        case .any(let list):
            let combined = list.flatMap(\.allowedContentTypes)
            return combined.isEmpty ? [.image, .movie] : combined
        case .not:
            return [.image, .movie]
        }
    }
}

public struct TepPhotosPickerItem: Equatable, Hashable, Sendable {
    public let itemIdentifier: String?
    public let supportedContentTypes: [UTType]
    public let fileURL: URL?
    private let inlineData: Data?

    nonisolated public init(
        itemIdentifier: String? = nil,
        supportedContentTypes: [UTType] = [.image],
        fileURL: URL? = nil,
        data: Data? = nil
    ) {
        self.itemIdentifier = itemIdentifier ?? fileURL?.lastPathComponent
        self.supportedContentTypes = supportedContentTypes
        self.fileURL = fileURL
        self.inlineData = data
    }

    public func loadTransferable<T>(type: T.Type) async throws -> T? {
        if type == Data.self {
            if let inlineData { return inlineData as? T }
            if let fileURL { return try Data(contentsOf: fileURL) as? T }
            return nil
        }
        if type == Image.self {
            let data = try inlineData ?? fileURL.map { try Data(contentsOf: $0) }
            return data.map { Image(data: $0) } as? T
        }
        if type == URL.self {
            return fileURL as? T
        }
        #if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
        if let type = type as? any Transferable.Type {
            let source = _TransferSource(types: supportedContentTypes, data: inlineData, file: fileURL)
            if let item = try await type._item(from: source) { return item as? T }
        }
        #endif
        TepDiagnostics.report("\(T.self) has no transfer representation that reads \(supportedContentTypes.map(\.identifier)).")
        return nil
    }
}

public enum TepPhotosPickerSelectionBehavior: String, Equatable, Hashable, Sendable {
    case `default`
    case ordered
    case continuous
    case continuousAndOrdered
}

public struct TepPhotosPicker<Label: View>: View {
    private let label: Label
    private let matching: TepPhotosPickerFilter?
    private let maxSelectionCount: Int?
    private let onPickURL: @MainActor (URL) -> Void
    @State private var isImporterPresented = false

    public init(
        selection: Binding<TepPhotosPickerItem?>,
        matching filter: TepPhotosPickerFilter? = nil,
        @ViewBuilder label: () -> Label
    ) {
        self.label = label()
        self.matching = filter
        self.maxSelectionCount = 1
        self.onPickURL = { url in
            selection.wrappedValue = TepPhotosPickerItem(
                itemIdentifier: url.lastPathComponent,
                supportedContentTypes: filter?.allowedContentTypes ?? [.image],
                fileURL: url
            )
        }
    }

    public init(
        selection: Binding<[TepPhotosPickerItem]>,
        maxSelectionCount: Int? = nil,
        selectionBehavior: TepPhotosPickerSelectionBehavior = .default,
        matching filter: TepPhotosPickerFilter? = nil,
        @ViewBuilder label: () -> Label
    ) {
        _ = selectionBehavior
        self.label = label()
        self.matching = filter
        self.maxSelectionCount = maxSelectionCount
        self.onPickURL = { url in
            let item = TepPhotosPickerItem(
                itemIdentifier: url.lastPathComponent,
                supportedContentTypes: filter?.allowedContentTypes ?? [.image],
                fileURL: url
            )
            var list = selection.wrappedValue
            if let max = maxSelectionCount, list.count >= max {
                list = Array(list.dropLast(list.count - max + 1))
            }
            list.append(item)
            selection.wrappedValue = list
        }
    }

    @_disfavoredOverload
    public init(
        _ title: String,
        selection: Binding<TepPhotosPickerItem?>,
        matching filter: TepPhotosPickerFilter? = nil
    ) where Label == Text {
        self.init(selection: selection, matching: filter) { Text(title) }
    }

    @_disfavoredOverload
    public init(
        _ title: String,
        selection: Binding<[TepPhotosPickerItem]>,
        maxSelectionCount: Int? = nil,
        matching filter: TepPhotosPickerFilter? = nil
    ) where Label == Text {
        self.init(selection: selection, maxSelectionCount: maxSelectionCount, matching: filter) { Text(title) }
    }

    public var body: some View {
        Button(action: { isImporterPresented = true }) {
            label
        }
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: matching?.allowedContentTypes ?? [.image, .movie]
        ) { result in
            if case .success(let url) = result {
                onPickURL(url)
            }
        }
    }
}

public extension View {
    func photosPicker(
        isPresented: Binding<Bool>,
        selection: Binding<TepPhotosPickerItem?>,
        matching filter: TepPhotosPickerFilter? = nil
    ) -> some View {
        self.fileImporter(
            isPresented: isPresented,
            allowedContentTypes: filter?.allowedContentTypes ?? [.image, .movie]
        ) { result in
            if case .success(let url) = result {
                selection.wrappedValue = TepPhotosPickerItem(
                    itemIdentifier: url.lastPathComponent,
                    supportedContentTypes: filter?.allowedContentTypes ?? [.image],
                    fileURL: url
                )
            }
        }
    }

    func photosPicker(
        isPresented: Binding<Bool>,
        selection: Binding<[TepPhotosPickerItem]>,
        maxSelectionCount: Int? = nil,
        selectionBehavior: TepPhotosPickerSelectionBehavior = .default,
        matching filter: TepPhotosPickerFilter? = nil
    ) -> some View {
        _ = selectionBehavior
        return self.fileImporter(
            isPresented: isPresented,
            allowedContentTypes: filter?.allowedContentTypes ?? [.image, .movie]
        ) { result in
            if case .success(let url) = result {
                let item = TepPhotosPickerItem(
                    itemIdentifier: url.lastPathComponent,
                    supportedContentTypes: filter?.allowedContentTypes ?? [.image],
                    fileURL: url
                )
                var list = selection.wrappedValue
                if let max = maxSelectionCount, list.count >= max {
                    list = Array(list.dropLast(list.count - max + 1))
                }
                list.append(item)
                selection.wrappedValue = list
            }
        }
    }
}
