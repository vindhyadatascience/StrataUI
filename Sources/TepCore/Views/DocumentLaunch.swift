import Foundation
#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#else
import TepUniformTypeIdentifiers
#endif

// The page that an app for documents starts with on a phone.

public struct DocumentLaunchGeometryProxy: Sendable {
    public var frame: CGRect
    public var titleViewFrame: CGRect
}

/// New Document, for the page that a document app starts with. Opening a file has a button of its own there.
public struct DefaultDocumentGroupLaunchActions: View {
    public init() {}
    public var body: some View { NewDocumentButton() }
}

private struct DocumentLaunchTitles: EnvironmentKey {
    static let defaultValue: (title: Text?, subtitle: Text?) = (nil, nil)
}

private extension EnvironmentValues {
    var documentLaunchTitles: (title: Text?, subtitle: Text?) {
        get { self[DocumentLaunchTitles.self] }
        set { self[DocumentLaunchTitles.self] = newValue }
    }
}

extension View {
    /// In place of the title that a `DocumentLaunchView` was given.
    public func documentLaunchTitle(_ title: Text) -> some View {
        transformEnvironment(\.documentLaunchTitles) { $0.title = title }
    }
    public func documentLaunchTitle(_ titleKey: LocalizedStringKey) -> some View { documentLaunchTitle(Text(titleKey)) }
    @_disfavoredOverload
    public func documentLaunchTitle<S: StringProtocol>(_ title: S) -> some View { documentLaunchTitle(Text(title)) }

    public func documentLaunchSubtitle(_ subtitle: Text) -> some View {
        transformEnvironment(\.documentLaunchTitles) { $0.subtitle = subtitle }
    }
    public func documentLaunchSubtitle(_ subtitleKey: LocalizedStringKey) -> some View { documentLaunchSubtitle(Text(subtitleKey)) }
    @_disfavoredOverload
    public func documentLaunchSubtitle<S: StringProtocol>(_ subtitle: S) -> some View { documentLaunchSubtitle(Text(subtitle)) }

    /// The system's file dialogs take no menus of an app's.
    public func documentBrowserContextMenu(@ViewBuilder _ menu: @escaping ([URL]?) -> some View) -> some View {
        _hasNoEffectYet()
        return self
    }
}

/// A title, the app's buttons and one to open a file; then what `onDocumentOpen` makes of the file.
public struct DocumentLaunchView<Actions: View, DocumentView: View>: View {
    private let title: Text
    private let contentTypes: [UTType]
    private let actions: Actions
    private let onDocumentOpen: (URL) -> DocumentView
    private let background: AnyView
    private let backAccessory: ((DocumentLaunchGeometryProxy) -> AnyView)?
    private let frontAccessory: ((DocumentLaunchGeometryProxy) -> AnyView)?
    @Environment(\.documentLaunchTitles) private var titles
    @State private var opened: URL?
    @State private var isChoosing = false
    @State private var failure: String?
    @State private var titleFrame = CGRect.zero

    private init(
        text: Text, _ contentTypes: [UTType], _ actions: Actions, _ onDocumentOpen: @escaping (URL) -> DocumentView, _ background: AnyView,
        back: ((DocumentLaunchGeometryProxy) -> AnyView)? = nil, front: ((DocumentLaunchGeometryProxy) -> AnyView)? = nil
    ) {
        (title, self.contentTypes, self.actions, self.onDocumentOpen, self.background) = (text, contentTypes, actions, onDocumentOpen, background)
        (backAccessory, frontAccessory) = (back, front)
    }

    public init(
        _ title: LocalizedStringKey, for contentTypes: [UTType], @ViewBuilder _ actions: () -> Actions,
        @ViewBuilder onDocumentOpen: @escaping (URL) -> DocumentView
    ) {
        self.init(text: Text(title), contentTypes, actions(), onDocumentOpen, AnyView(EmptyView()))
    }

    public init(
        _ title: LocalizedStringKey, for contentTypes: [UTType], @ViewBuilder _ actions: () -> Actions,
        @ViewBuilder onDocumentOpen: @escaping (URL) -> DocumentView, @ViewBuilder background: () -> some View
    ) {
        self.init(text: Text(title), contentTypes, actions(), onDocumentOpen, AnyView(background()))
    }

    public init(
        _ title: LocalizedStringKey, for contentTypes: [UTType], @ViewBuilder _ actions: () -> Actions,
        @ViewBuilder onDocumentOpen: @escaping (URL) -> DocumentView, @ViewBuilder background: () -> some View,
        @ViewBuilder backgroundAccessoryView: @escaping (DocumentLaunchGeometryProxy) -> some View
    ) {
        self.init(text: Text(title), contentTypes, actions(), onDocumentOpen, AnyView(background()),
                  back: { AnyView(backgroundAccessoryView($0)) })
    }

    public init(
        _ title: LocalizedStringKey, for contentTypes: [UTType], @ViewBuilder _ actions: () -> Actions,
        @ViewBuilder onDocumentOpen: @escaping (URL) -> DocumentView, @ViewBuilder background: () -> some View,
        @ViewBuilder overlayAccessoryView: @escaping (DocumentLaunchGeometryProxy) -> some View
    ) {
        self.init(text: Text(title), contentTypes, actions(), onDocumentOpen, AnyView(background()),
                  front: { AnyView(overlayAccessoryView($0)) })
    }

    public init(
        _ title: LocalizedStringKey, for contentTypes: [UTType], @ViewBuilder _ actions: () -> Actions,
        @ViewBuilder onDocumentOpen: @escaping (URL) -> DocumentView, @ViewBuilder background: () -> some View,
        @ViewBuilder backgroundAccessoryView: @escaping (DocumentLaunchGeometryProxy) -> some View,
        @ViewBuilder overlayAccessoryView: @escaping (DocumentLaunchGeometryProxy) -> some View
    ) {
        self.init(text: Text(title), contentTypes, actions(), onDocumentOpen, AnyView(background()),
                  back: { AnyView(backgroundAccessoryView($0)) }, front: { AnyView(overlayAccessoryView($0)) })
    }

    public var body: some View {
        if let opened {
            onDocumentOpen(opened)
        } else {
            page
        }
    }

    private var page: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                (titles.title ?? title).font(.largeTitle).bold().multilineTextAlignment(.center)
                if let subtitle = titles.subtitle { subtitle.foregroundStyle(.secondary).multilineTextAlignment(.center) }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("launch")) } action: { titleFrame = $0 }
            VStack(spacing: 12) {
                actions.buttonStyle(.borderedProminent)
                Button("Open...") { isChoosing = true }
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { accessory(backAccessory) }
        .background { background }
        .overlay { accessory(frontAccessory).allowsHitTesting(false) }
        .coordinateSpace(name: "launch")
        .fileImporter(isPresented: $isChoosing, allowedContentTypes: contentTypes) { result in
            switch result {
            case .success(let url): opened = url
            case .failure(let error): failure = error.localizedDescription
            }
        }
        .alert("The document has a problem", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") {}
        } message: {
            Text(verbatim: failure ?? "")
        }
    }

    @ViewBuilder private func accessory(_ make: ((DocumentLaunchGeometryProxy) -> AnyView)?) -> some View {
        if let make {
            GeometryReader { room in
                make(DocumentLaunchGeometryProxy(frame: CGRect(origin: .zero, size: room.size), titleViewFrame: titleFrame))
            }
        }
    }
}

/// Accepted, and without effect: a `DocumentGroup` starts with a new document, or with a button to open one.
public struct DocumentGroupLaunchScene<Actions: View>: Scene {
    public init(_ title: Text? = nil, @ViewBuilder _ actions: () -> Actions) { _hasNoEffectYet() }
    public init(_ title: LocalizedStringKey, @ViewBuilder _ actions: () -> Actions) { _hasNoEffectYet() }
    public init(_ title: LocalizedStringKey, @ViewBuilder _ actions: () -> Actions, @ViewBuilder background: () -> some View) {
        _hasNoEffectYet()
    }
    public init(
        _ title: LocalizedStringKey, @ViewBuilder _ actions: () -> Actions, @ViewBuilder background: () -> some View,
        @ViewBuilder backgroundAccessoryView: @escaping (DocumentLaunchGeometryProxy) -> some View
    ) { _hasNoEffectYet() }
    public init(
        _ title: LocalizedStringKey, @ViewBuilder _ actions: () -> Actions, @ViewBuilder background: () -> some View,
        @ViewBuilder overlayAccessoryView: @escaping (DocumentLaunchGeometryProxy) -> some View
    ) { _hasNoEffectYet() }
    public init(
        _ title: LocalizedStringKey, @ViewBuilder _ actions: () -> Actions, @ViewBuilder background: () -> some View,
        @ViewBuilder backgroundAccessoryView: @escaping (DocumentLaunchGeometryProxy) -> some View,
        @ViewBuilder overlayAccessoryView: @escaping (DocumentLaunchGeometryProxy) -> some View
    ) { _hasNoEffectYet() }

    public typealias Body = Never
    public var body: Never { fatalError("DocumentGroupLaunchScene is a primitive scene") }
}

extension DocumentGroupLaunchScene: _SceneContentProvider {
    func _extractPrimarySceneView() -> AnyView? { nil }
    func _collectScenes(into collected: inout _CollectedScenes) {}
}
