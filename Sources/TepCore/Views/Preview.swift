// `#Preview` and `@Previewable` for builds outside Apple platforms (strata-7f4.16). Apple builds
// get them from SwiftUI. Previews only run in Xcode, so here they type-check and expand to nothing.
#if TEPUI_PREVIEW_MACROS

/// Names the trait sets `PreviewTrait` takes, as in SwiftUI (`PreviewTrait<Preview.ViewTraits>`).
public struct Preview: Sendable {
    public enum ViewTraits: Sendable {}
}

/// A preview trait such as `.sizeThatFitsLayout` or `.landscapeLeft`. Recorded, never applied.
public struct PreviewTrait<T>: Sendable {
    public let name: String

    nonisolated init(_ name: String) {
        self.name = name
    }
}

public extension PreviewTrait where T == Preview.ViewTraits {
    static var defaultLayout: Self { Self("defaultLayout") }
    static var sizeThatFitsLayout: Self { Self("sizeThatFitsLayout") }
    static func fixedLayout(width: CGFloat, height: CGFloat) -> Self { Self("fixedLayout(\(width), \(height))") }
    static var portrait: Self { Self("portrait") }
    static var portraitUpsideDown: Self { Self("portraitUpsideDown") }
    static var landscapeLeft: Self { Self("landscapeLeft") }
    static var landscapeRight: Self { Self("landscapeRight") }
}

/// The preview that a `PreviewModifier` is for.
public struct PreviewModifierContent: View {
    public var body: some View { EmptyView() }
}

/// Sets up what several previews share. Type-checked only, like the previews themselves.
@MainActor @preconcurrency
public protocol PreviewModifier {
    associatedtype Context = Void
    associatedtype Body: View
    typealias Content = PreviewModifierContent

    static func makeSharedContext() async throws -> Context
    @ViewBuilder func body(content: Content, context: Context) -> Body
}

public extension PreviewModifier where Context == Void {
    static func makeSharedContext() async throws {}
}

public extension PreviewTrait where T == Preview.ViewTraits {
    static func modifier(_ modifier: some PreviewModifier) -> Self { Self("modifier(\(type(of: modifier)))") }
}

@freestanding(declaration)
public macro Preview<Content: View>(
    _ name: String? = nil,
    @ViewBuilder body: @escaping @MainActor () -> Content
) = #externalMacro(module: "TepPreviewMacros", type: "PreviewMacro")

@freestanding(declaration)
public macro Preview<Content: View>(
    _ name: String? = nil,
    traits: PreviewTrait<Preview.ViewTraits>,
    _ additionalTraits: PreviewTrait<Preview.ViewTraits>...,
    @ViewBuilder body: @escaping @MainActor () -> Content
) = #externalMacro(module: "TepPreviewMacros", type: "PreviewMacro")

@attached(peer)
public macro Previewable() = #externalMacro(module: "TepPreviewMacros", type: "PreviewableMacro")

/// Synthesizes an `EnvironmentKey` (or `TransactionKey` / `FocusedValueKey` / `ContainerValueKey`)
/// and `get`/`set` accessors for properties declared with `@Entry` in extensions (SwiftUI iOS 18+).
@attached(accessor)
@attached(peer, names: prefixed(__Key_))
public macro Entry() = #externalMacro(module: "TepPreviewMacros", type: "EntryMacro")

/// Makes `animatableData` for a view or shape from its stored variables, which need a written type
/// (SwiftUI iOS 26+). Mark those that can't be animated `@AnimatableIgnored`.
@attached(extension, conformances: Animatable, names: named(animatableData))
public macro Animatable() = #externalMacro(module: "TepPreviewMacros", type: "AnimatableMacro")

/// Marks a stored property to be excluded from `@Animatable` synthesis (SwiftUI iOS 26+).
@attached(peer)
public macro AnimatableIgnored() = #externalMacro(module: "TepPreviewMacros", type: "AnimatableIgnoredMacro")

#endif
