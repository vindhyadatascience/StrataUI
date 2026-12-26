import SwiftUI
import UniformTypeIdentifiers
#if !os(iOS) && !os(macOS)
import TepCore

/// A document app in a page, whose unsaved text has to outlive the end of the process.
struct DraftsScreen: View {
    var body: some View { AppSceneView(LetterApp()) }
}

private struct LetterApp: App {
    var body: some Scene {
        DocumentGroup(newDocument: Letter()) { file in
            VStack {
                Text("letter \(file.document.text)")
                Button("Write more") { file.$document.wrappedValue.text += " more" }
            }
        }
    }
}

private struct Letter: FileDocument {
    static let readableContentTypes: [UTType] = [.plainText]
    var text = "empty"
    init() {}
    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: Data(text.utf8)) }
}
#endif
