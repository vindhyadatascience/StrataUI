@_exported import Foundation
#if os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit)
@_exported import AppKit
#else
@_exported import TepCore
@_exported import TepCoreGraphics
#endif
