import Foundation

// Non-Apple Foundation convenience polyfills matching Apple iOS 16+ / macOS 13+ Foundation APIs
// so unmodified SwiftUI apps compile cleanly across Android, Linux, and Windows.

#if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
public extension URL {
    nonisolated static var applicationSupportDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
    }

    nonisolated static var cachesDirectory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
    }

    nonisolated static var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
    }

    nonisolated static var downloadsDirectory: URL {
        FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? documentsDirectory
    }

    nonisolated static var desktopDirectory: URL {
        FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
            ?? documentsDirectory
    }

    nonisolated static var temporaryDirectory: URL {
        FileManager.default.temporaryDirectory
    }

    nonisolated static var homeDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
    }

    nonisolated func startAccessingSecurityScopedResource() -> Bool {
        true
    }

    nonisolated func stopAccessingSecurityScopedResource() {}
}

/// Passthrough `autoreleasepool` polyfill for non-Objective-C platforms (Android, Linux, Windows).
@inlinable
public func autoreleasepool<Result>(invoking body: () throws -> Result) rethrows -> Result {
    try body()
}
#endif
