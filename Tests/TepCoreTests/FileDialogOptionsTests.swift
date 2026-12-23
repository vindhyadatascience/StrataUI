import Foundation
import Testing
@testable import TepCore

@Suite("What file dialogs are asked for") @MainActor
struct FileDialogOptionsTests {
    private final class Handler: FileDialogHandler {
        var requests: [FileDialogRequest] = []
        var answer: [URL] = []
        func present(_ request: FileDialogRequest, completion: @escaping @MainActor (Result<[URL], any Error>) -> Void) {
            requests.append(request)
            completion(.success(answer))
        }
    }

    @Observable @MainActor
    fileprivate final class Model {
        var isPresented = false
        var photos: [TepPhotosPickerItem] = [TepPhotosPickerItem(itemIdentifier: "earlier")]
    }

    private func present(_ model: Model, _ handler: Handler, _ view: some View) {
        let reconciler = Reconciler(backend: MockBackend(autoFlush: true))
        reconciler.mount(view.environment(\.fileDialogHandler, handler))
        model.isPresented = true
        reconciler.flushIfNeeded()
        reconciler.unmount()
    }

    @Test("Labels around a file modifier reach its dialog")
    func labels() {
        let model = Model(), handler = Handler()
        let isPresented = Binding(get: { model.isPresented }, set: { model.isPresented = $0 })
        present(model, handler, Text(verbatim: "a")
            .fileImporter(isPresented: isPresented, allowedContentTypes: [.folder]) { _ in }
            .fileDialogConfirmationLabel(TepCore.Text(verbatim: "Use").content)
            .fileDialogMessage(TepCore.Text(verbatim: "Where are they?").content))
        #expect(handler.requests.map(\.confirmationLabel) == ["Use"] && handler.requests.map(\.message) == ["Where are they?"])
        #expect(handler.requests.first?.picksPhotos == false)
    }

    @Test("Several photos are picked at once and replace the selection", arguments: [nil, 2])
    func photos(most: Int?) {
        let model = Model(), handler = Handler()
        handler.answer = ["a.png", "b.jpg", "c.png"].map { URL(fileURLWithPath: "/tmp/\($0)") }
        let isPresented = Binding(get: { model.isPresented }, set: { model.isPresented = $0 })
        let photos = Binding(get: { model.photos }, set: { model.photos = $0 })
        present(model, handler, Text(verbatim: "a").photosPicker(
            isPresented: isPresented, selection: photos, maxSelectionCount: most, matching: .images))
        #expect(handler.requests.map(\.allowsMultipleSelection) == [true] && handler.requests.first?.picksPhotos == true)
        #expect(model.photos.map(\.itemIdentifier) == Array(["a.png", "b.jpg", "c.png"].prefix(most ?? 3)))
    }
}
