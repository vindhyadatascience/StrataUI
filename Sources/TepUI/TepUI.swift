// TepUI — Unified cross-platform SwiftUI entry point.
//
// Platform routing:
// - Apple (iOS, iPadOS, macOS): Zero-overhead re-export of Apple's real SwiftUI
//   plus native Apple implementations of TepUI's adaptive primitives (AppleAdaptive.swift).
// - Android: Re-exports TepCore + TepAdaptive + TepAndroid (or SkipFuseUI interop).
// - Windows: Re-exports TepCore + TepAdaptive + TepWinUI (WinUI 3 via swift-winrt).
// - Linux: Re-exports TepCore + TepAdaptive + TepGTK (GTK4 + libadwaita).
//
// To test the desktop SwiftUI engine directly on macOS, import `TepCore`
// (and `TepAdaptive`) or define `-DTEPUI_FORCE_DESKTOP`.

#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(SwiftUI) && !TEPUI_FORCE_DESKTOP
@_exported import SwiftUI
#elseif os(Android) && canImport(SkipFuseUI) && TEPUI_USE_SKIP_FUSE
@_exported import SkipFuseUI
#else
@_exported import TepCore
@_exported import TepAdaptive
#if canImport(Observation)
@_exported import Observation
#endif

#if os(Android)
@_exported import TepAndroid
#elseif os(Windows)
@_exported import TepWinUI
#elseif os(Linux)
@_exported import TepGTK
#endif
#endif

/// Runtime platform identification for diagnostics and adaptive defaults.
public enum TepPlatform: String, Sendable, Equatable {
    case apple
    case android
    case windowsWinUI3
    case linuxGTK4Adwaita
    case desktopHeadless

    public static var current: TepPlatform {
        #if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(SwiftUI) && !TEPUI_FORCE_DESKTOP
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
