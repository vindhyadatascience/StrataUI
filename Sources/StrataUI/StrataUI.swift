// StrataUI — Unified cross-platform SwiftUI entry point.
//
// Platform routing:
// - Apple (iOS, iPadOS, macOS): Zero-overhead re-export of Apple's real SwiftUI
//   plus native Apple implementations of StrataUI's adaptive primitives (AppleAdaptive.swift).
// - Android: Re-exports StrataCore + StrataAdaptive + StrataAndroid (or SkipFuseUI interop).
// - Windows: Re-exports StrataCore + StrataAdaptive + StrataWinUI (WinUI 3 via swift-winrt).
// - Linux: Re-exports StrataCore + StrataAdaptive + StrataGTK (GTK4 + libadwaita).
//
// To test the desktop SwiftUI engine directly on macOS, import `StrataCore`
// (and `StrataAdaptive`) or define `-DSTRATA_FORCE_DESKTOP`.

#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(SwiftUI) && !STRATA_FORCE_DESKTOP
@_exported import SwiftUI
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
        #if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(SwiftUI) && !STRATA_FORCE_DESKTOP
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
