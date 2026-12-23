// Tips on screen: between other views, or in a popover. No arrow points at what they are about.

import Foundation
import TepCore

public struct TipView<Content: Tip>: View {
    private let tip: Content?
    private let isPresented: Binding<Bool>?
    private let action: @MainActor @Sendable (Tips.Action) -> Void

    public init(
        _ tip: (any Tip)?, isPresented: Binding<Bool>? = nil, arrowEdge: Edge? = nil,
        action: @escaping @MainActor @Sendable (Tips.Action) -> Void = { _ in }
    ) where Content == AnyTip {
        self.tip = tip.map { AnyTip($0) }
        self.isPresented = isPresented
        self.action = action
    }

    public init<AnchorID: Hashable & Sendable>(
        _ tip: (any Tip)?, isPresented: Binding<Bool>? = nil, arrowEdge: Edge? = nil, anchorID: AnchorID,
        action: @escaping @MainActor @Sendable (Tips.Action) -> Void = { _ in }
    ) where Content == AnyTip {
        self.init(tip, isPresented: isPresented, arrowEdge: arrowEdge, action: action)
    }

    @_disfavoredOverload
    public init(_ tip: Content, arrowEdge: Edge? = nil, action: @escaping @MainActor @Sendable (Tips.Action) -> Void = { _ in }) {
        self.tip = tip
        isPresented = nil
        self.action = action
    }

    public var body: some View {
        if let tip, tip.shouldDisplay, isPresented?.wrappedValue != false {
            _TipCard(tip: AnyTip(tip), isInPopover: false, close: { isPresented?.wrappedValue = false }, action: action)
                .id(tip.id)
        }
    }
}

private struct _TipCard: View {
    let tip: AnyTip
    let isInPopover: Bool
    let close: @MainActor () -> Void
    let action: @MainActor @Sendable (Tips.Action) -> Void
    @Environment(\.tipLook) private var look
    @State private var start: Date?

    var body: some View {
        let configuration = TipViewStyleConfiguration(tip: tip.base, look: look) { performed in
            performed.handler()
            action(performed)
        } close: {
            tip.invalidate(reason: .tipClosed)
            close()
        }
        Group {
            if let style = look.style { style._body(configuration) } else { _TipLayout(configuration: configuration, isSmall: false) }
        }
        .padding(12)
        .background {
            if let background = look.background {
                background(look.cornerRadius ?? 12)
            } else if !isInPopover {
                RoundedRectangle(cornerRadius: look.cornerRadius ?? 12).fill(Color.secondary.opacity(0.12))
            }
        }
        .onAppear {
            start = Date()
            TipStore.shared.appeared(tip.id)
        }
        .onDisappear {
            TipStore.shared.disappeared(tip, after: start.map { Date().timeIntervalSince($0) } ?? 0)
            start = nil
        }
        .task(id: tip.id) {
            guard let seconds = TipStore.shared.secondsLeft(for: tip) else { return }
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { tip.invalidate(reason: .displayDurationExceeded) }
        }
    }
}

private struct _TipLayout: View {
    let configuration: TipViewStyleConfiguration
    let isSmall: Bool

    var body: some View {
        HStack(alignment: isSmall ? .center : .top, spacing: 12) {
            if let image = configuration.image {
                let size = configuration.look.imageSize ?? (isSmall ? CGSize(width: 20, height: 20) : CGSize(width: 32, height: 32))
                configuration.look.imageStyle(AnyView(image.resizable().scaledToFit().frame(width: size.width, height: size.height)))
            }
            VStack(alignment: .leading, spacing: 4) {
                if let title = configuration.title { title.font(isSmall ? .subheadline : .headline) }
                if !isSmall, let message = configuration.message { message.font(.subheadline).foregroundStyle(.secondary) }
                if !isSmall {
                    ForEach(configuration.actions) { action in
                        Button { action.handler() } label: { action.label() }.buttonStyle(.borderless)
                    }
                }
            }
            Spacer(minLength: 0)
            Button { configuration.close() } label: { Image(systemName: "xmark") }
                .buttonStyle(.borderless)
                .accessibilityLabel("Close")
        }
    }
}

private struct _PopoverTip<Content: View>: View {
    let content: Content
    let tip: AnyTip?
    let isPresented: Binding<Bool>?
    let action: @MainActor @Sendable (Tips.Action) -> Void
    /// The tip that was dismissed without closing it: it comes back with the view.
    @State private var dismissed: String?

    var body: some View {
        content.popover(isPresented: Binding {
            tip.map { $0.shouldDisplay && dismissed != $0.id && isPresented?.wrappedValue != false } ?? false
        } set: { shows in
            if !shows { hide() }
        }) {
            if let tip { _TipCard(tip: tip, isInPopover: true, close: hide, action: action).frame(width: 300) }
        }
    }

    private func hide() {
        dismissed = tip?.id
        isPresented?.wrappedValue = false
    }
}

public extension View {
    func popoverTip(
        _ tip: (any Tip)?, isPresented: Binding<Bool>? = nil, attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge? = nil, action: @escaping @MainActor @Sendable (Tips.Action) -> Void = { _ in }
    ) -> some View {
        _PopoverTip(content: self, tip: tip.map { AnyTip($0) }, isPresented: isPresented, action: action)
    }

    func popoverTip(
        _ tip: (any Tip)?, isPresented: Binding<Bool>? = nil, attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdges: Edge.Set, action: @escaping @MainActor @Sendable (Tips.Action) -> Void = { _ in }
    ) -> some View {
        popoverTip(tip, isPresented: isPresented, attachmentAnchor: attachmentAnchor, action: action)
    }

    func tipBackground<S: ShapeStyle>(_ style: S) -> some View {
        transformEnvironment(\.tipLook) { $0.background = { AnyView(RoundedRectangle(cornerRadius: $0).fill(style)) } }
    }

    func tipCornerRadius(_ cornerRadius: CGFloat, antialiased: Bool = true) -> some View {
        transformEnvironment(\.tipLook) { $0.cornerRadius = cornerRadius }
    }

    func tipImageSize(_ size: CGSize) -> some View {
        transformEnvironment(\.tipLook) { $0.imageSize = size }
    }

    func tipImageStyle<S: ShapeStyle>(_ style: S) -> some View {
        transformEnvironment(\.tipLook) { $0.imageStyle = { AnyView($0.foregroundStyle(style)) } }
    }

    /// Only the first style is used.
    func tipImageStyle<S1: ShapeStyle, S2: ShapeStyle>(_ primary: S1, _ secondary: S2) -> some View { tipImageStyle(primary) }

    func tipViewStyle(_ style: some TipViewStyle) -> some View {
        transformEnvironment(\.tipLook) { $0.style = style }
    }

    /// For the arrow of a `TipView`, which isn't drawn.
    func tipAnchor<AnchorID: Hashable & Sendable>(_ id: AnchorID) -> some View { self }
}

// MARK: Styles

@MainActor @preconcurrency
public protocol TipViewStyle {
    typealias Configuration = TipViewStyleConfiguration
    associatedtype Body: View
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

private extension TipViewStyle {
    func _body(_ configuration: Configuration) -> AnyView { AnyView(makeBody(configuration: configuration)) }
}

@MainActor
public struct TipViewStyleConfiguration {
    public let tip: any Tip
    let look: TipLook
    let perform: @MainActor (Tips.Action) -> Void
    let close: @MainActor () -> Void

    public var title: Text? { tip.title }
    public var message: Text? { tip.message }
    public var image: Image? { tip.image }
    /// With handlers that also tell the view that shows the tip.
    public var actions: [Tips.Action] {
        tip.actions.map { action in
            var telling = Tips.Action(id: action.id, perform: { perform(action) }, action.label)
            telling.index = action.index
            return telling
        }
    }
}

/// A line with the image and the title.
public struct MiniTipViewStyle: TipViewStyle {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { _TipLayout(configuration: configuration, isSmall: true) }
}

public extension TipViewStyle where Self == MiniTipViewStyle {
    nonisolated static var miniTip: MiniTipViewStyle { MiniTipViewStyle() }
}

struct TipLook {
    var style: (any TipViewStyle)?
    var background: (@MainActor (CGFloat) -> AnyView)?
    var cornerRadius: CGFloat?
    var imageSize: CGSize?
    var imageStyle: @MainActor (AnyView) -> AnyView = { AnyView($0.foregroundStyle(.tint)) }
}

private struct TipLookKey: EnvironmentKey {
    static var defaultValue: TipLook { TipLook() }
}

extension EnvironmentValues {
    var tipLook: TipLook {
        get { self[TipLookKey.self] }
        set { self[TipLookKey.self] = newValue }
    }
}
