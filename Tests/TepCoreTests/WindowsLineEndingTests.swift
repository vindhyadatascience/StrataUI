// This file has Windows line endings, which .gitattributes keeps, as sources checked out on Windows do.
import Testing
@testable import TepCore

#if !os(macOS) && !os(iOS)
extension EnvironmentValues {
    /// A comment above the declaration.
    @Entry var windowsLineEndingNote: String? = nil
    // Another one.
    @Entry var windowsLineEndingCount = 1 // and one after it
}

@Suite("Windows line endings")
struct WindowsLineEndingTests {
    @Test("@Entry works below a comment in a file with Windows line endings")
    @MainActor
    func entryBelowComment() {
        var values = EnvironmentValues()
        #expect(values.windowsLineEndingNote == nil && values.windowsLineEndingCount == 1)
        values.windowsLineEndingNote = "note"
        #expect(values.windowsLineEndingNote == "note")
    }
}
#endif
