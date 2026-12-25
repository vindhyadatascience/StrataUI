import Foundation
import Testing

/// TepUI makes modules named as Apple's. `#if canImport(Combine)` in the code they are made of is
/// false in a clean build and true in the next one, which finds the module that the first made.
@Suite("Checks for Apple's modules")
struct OwnModuleChecksTests {
    private static let own = [
        "SwiftUI", "Combine", "UniformTypeIdentifiers", "OSLog", "os", "CoreGraphics", "CoreTransferable", "Accessibility", "StoreKit",
        "Charts", "AVKit", "PhotosUI", "SwiftData", "CoreLocation", "CoreMedia", "TipKit", "MapKit",
    ]

    /// Whether the line asks only for the module, and not for the platform.
    private static func isWrong(_ line: String) -> Bool {
        line.hasPrefix("#if") && !line.contains("os(macOS)") && own.contains { line.contains("canImport(\($0))") }
    }

    @Test("They ask for the platform too")
    func platforms() throws {
        #expect(Self.isWrong("#if !canImport(Combine)"))
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources")
        guard let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil) else { return }
        var wrong: [String] = []
        for case let file as URL in files where file.pathExtension == "swift" && file.lastPathComponent != "AppleAdaptive.swift" {
            guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
            for line in text.split(separator: "\n").map({ $0.trimmingCharacters(in: .whitespaces) }) where Self.isWrong(line) {
                wrong.append("\(file.lastPathComponent): \(line)")
            }
        }
        #expect(wrong.isEmpty)
    }

    @Test("Kotlin functions that C asks for by name are kept when an app is shrunk")
    func keptFunctions() throws {
        let android = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/TepAndroid/Android")
        let c = try String(contentsOf: android.appendingPathComponent("src/main/cpp/tepui_jni.c"), encoding: .utf8)
        let kept = try String(contentsOf: android.appendingPathComponent("consumer-rules.pro"), encoding: .utf8)
        let names = c.components(separatedBy: "GetStaticMethodID(env, bridge, \"").dropFirst().compactMap { $0.split(separator: "\"").first }
        #expect(names.contains("readClipboard") && names.contains("measureText"))
        for name in names { #expect(kept.contains(" \(name)("), "consumer-rules.pro lacks \(name)") }
    }
}
