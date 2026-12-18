// StrataUI — Unified cross-platform SwiftUI entry point.
//
// Platform routing:
// - Apple (iOS, iPadOS, macOS): Zero-overhead re-export of Apple's real SwiftUI
//   plus native Apple implementations of StrataUI's adaptive primitives.
// - Android: Re-exports SkipFuseUI when compiled in a Skip Fuse project.
// - Windows: Re-exports StrataCore + StrataAdaptive + StrataWinUI (WinUI 3 via swift-winrt).
// - Linux: Re-exports StrataCore + StrataAdaptive + StrataGTK (GTK4 + libadwaita).
//
// To test the desktop SwiftUI engine directly on macOS, import `StrataCore`
// (and `StrataAdaptive`) or define `-DSTRATA_FORCE_DESKTOP`.

#if canImport(SwiftUI) && !STRATA_FORCE_DESKTOP
@_exported import SwiftUI
import StrataAdaptive

// Re-export pure value types from StrataAdaptive without pulling in StrataCore.View / StrataCore.Binding.
public typealias StrataPlatformCapabilities = StrataAdaptive.PlatformCapabilities
public typealias StrataPlatformIdiom = StrataAdaptive.PlatformIdiom
public typealias StrataAdaptiveDestination<ID: Hashable & Sendable> = StrataAdaptive.AdaptiveDestination<ID>

private struct ApplePlatformCapabilitiesKey: SwiftUI.EnvironmentKey {
    static let defaultValue: StrataPlatformCapabilities = {
        #if os(macOS)
        return .desktop
        #else
        return .phone
        #endif
    }()
}

public extension SwiftUI.EnvironmentValues {
    var platformCapabilities: StrataPlatformCapabilities {
        get { self[ApplePlatformCapabilitiesKey.self] }
        set { self[ApplePlatformCapabilitiesKey.self] = newValue }
    }
}

/// Apple-native `AdaptiveShell` backed directly by real `SwiftUI.NavigationSplitView`
/// and `SwiftUI.TabView`—API-compatible with `StrataAdaptive.AdaptiveShell` on Windows/Linux.
@MainActor
public struct AdaptiveShell<ID: Hashable & Sendable, Detail: SwiftUI.View>: SwiftUI.View {
    @SwiftUI.Environment(\.platformCapabilities) private var capabilities
    #if os(iOS)
    @SwiftUI.Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    public let title: String
    public let destinations: [StrataAdaptiveDestination<ID>]
    @SwiftUI.Binding private var selection: ID
    private let detail: @MainActor (ID) -> Detail

    public init(
        title: String,
        destinations: [StrataAdaptiveDestination<ID>],
        selection: SwiftUI.Binding<ID>,
        @SwiftUI.ViewBuilder detail: @escaping @MainActor (ID) -> Detail
    ) {
        self.title = title
        self.destinations = destinations
        self._selection = selection
        self.detail = detail
    }

    private var usesCompactChrome: Bool {
        #if os(iOS)
        return capabilities.prefersCompactNavigation || horizontalSizeClass == .compact
        #else
        return capabilities.prefersCompactNavigation
        #endif
    }

    public var body: some SwiftUI.View {
        if usesCompactChrome {
            SwiftUI.TabView(selection: $selection) {
                ForEach(destinations) { dest in
                    SwiftUI.NavigationStack {
                        detail(dest.id)
                            .navigationTitle(dest.title)
                    }
                    .tabItem {
                        SwiftUI.Label(dest.title, systemImage: dest.systemImage)
                    }
                    .tag(dest.id)
                }
            }
        } else {
            SwiftUI.NavigationSplitView {
                SwiftUI.List(destinations) { dest in
                    SwiftUI.Button {
                        selection = dest.id
                    } label: {
                        SwiftUI.Label(dest.title, systemImage: dest.systemImage)
                    }
                }
                .navigationTitle(title)
            } detail: {
                SwiftUI.NavigationStack {
                    detail(selection)
                }
            }
        }
    }
}

#elseif os(Android) && canImport(SkipFuseUI) && STRATA_USE_SKIP_FUSE
@_exported import SkipFuseUI
#else
@_exported import StrataCore
@_exported import StrataAdaptive

#if os(Android)
@_exported import StrataAndroid
#elseif os(Windows)
@_exported import StrataWinUI
#elseif os(Linux)
@_exported import StrataGTK
#endif
#endif

/// Runtime platform identification for diagnostics and adaptive defaults.
public enum StrataPlatform: String, Sendable, Equatable {
    case apple
    case android
    case windowsWinUI3
    case linuxGTK4Adwaita
    case desktopHeadless

    public static var current: StrataPlatform {
        #if canImport(SwiftUI) && !STRATA_FORCE_DESKTOP
        return .apple
        #elseif os(Android)
        return .android
        #elseif os(Windows)
        return .windowsWinUI3
        #elseif os(Linux)
        return .linuxGTK4Adwaita
        #else
        return .desktopHeadless
        #endif
    }
}
