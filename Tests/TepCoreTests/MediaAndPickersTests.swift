import Foundation
import Testing
import TepCore
import TepGTK
import TepWinUI
import TepAndroid
import TepAVKit
import TepPhotosUI

@MainActor
private final class StubPhotoFileDialogHandler: FileDialogHandler {
    let urlToReturn: URL
    var lastRequest: FileDialogRequest?

    init(urlToReturn: URL) {
        self.urlToReturn = urlToReturn
    }

    func present(_ request: FileDialogRequest) -> Result<URL, any Error> {
        lastRequest = request
        return .success(urlToReturn)
    }
}

@Suite("Cross-Platform VideoPlayer (TepAVKit) & PhotosPicker (TepPhotosUI)")
struct MediaAndPickersTests {

    @Test("TepVideoPlayer tracks @Observable TepAVPlayer state and maps natively across GTK4, WinUI 3, and Android")
    @MainActor
    func videoPlayerTracksObservablePlayerAndBackendMappings() {
        let url = URL(string: "https://example.com/sample.mp4")!
        let player = TepAVPlayer(url: url)
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(
            TepVideoPlayer(player: player) {
                TepCore.Text("Overlay Badge")
            }
        )

        let videoWidget = backend.findFirst(kind: .videoPlayer)
        #expect(videoWidget != nil)
        #expect(videoWidget?.descriptor.properties.urlString == "https://example.com/sample.mp4")
        #expect(videoWidget?.descriptor.properties.isOn == false)
        #expect(videoWidget?.children.count == 1)

        // Mutating @Observable TepAVPlayer triggers live reconciliation
        player.play()
        player.volume = 0.5
        reconciler.flushIfNeeded()

        let updated = backend.findFirst(kind: .videoPlayer)
        #expect(updated?.descriptor.properties.isOn == true)
        #expect(abs((updated?.descriptor.properties.doubleValue ?? 0) - 0.5) < 0.001)

        // Verify native widget mappings across all 3 non-Apple backends
        #expect(GTK4AdwaitaBackend.nativeWidgetName(for: .videoPlayer) == "GtkVideo")
        #expect(WinUI3Backend.nativeControlName(for: .videoPlayer) == "Microsoft.UI.Xaml.Controls.MediaPlayerElement")
        #expect(ComposeBackend.nativeComposableName(for: .videoPlayer) == "android.widget.VideoView")
    }

    @Test("TepPhotosPicker invokes FileDialogHandler with media UTTypes and loads transferable Data")
    @MainActor
    func photosPickerSelectsAndLoadsData() async throws {
        let tmpFile = FileManager.default.temporaryDirectory
            .appendingPathComponent("tepui-photo-\(UUID().uuidString).png")
        let sampleBytes = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        try sampleBytes.write(to: tmpFile)
        defer { try? FileManager.default.removeItem(at: tmpFile) }

        let dialogHandler = StubPhotoFileDialogHandler(urlToReturn: tmpFile)
        var pickedItem: TepPhotosPickerItem?
        let binding = TepCore.Binding<TepPhotosPickerItem?>(
            get: { pickedItem },
            set: { pickedItem = $0 }
        )

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            TepPhotosPicker("Choose Photo", selection: binding, matching: .images)
                .environment(\.fileDialogHandler, dialogHandler)
        )

        let button = backend.findFirst(kind: .button)
        #expect(button != nil)
        if let handle = button?.handle {
            backend.tap(handle)
        }
        reconciler.flushIfNeeded()

        #expect(dialogHandler.lastRequest?.mode == .open)
        #expect(pickedItem?.fileURL == tmpFile)
        let loaded = try await pickedItem?.loadTransferable(type: Data.self)
        #expect(loaded == sampleBytes)
    }

    @Test("TepPhotosPickerFilter maps images, videos, and composite filters to expected UTTypes")
    func photosPickerFilterMappings() {
        let imgTypes = TepPhotosPickerFilter.images.allowedContentTypes.map(\.identifier)
        #expect(imgTypes.contains("public.image"))
        let vidTypes = TepPhotosPickerFilter.videos.allowedContentTypes.map(\.identifier)
        #expect(vidTypes.contains("public.movie"))
        let both = TepPhotosPickerFilter.any(of: [.images, .videos]).allowedContentTypes.map(\.identifier)
        #expect(both.contains("public.image"))
        #expect(both.contains("public.movie"))
    }
}
