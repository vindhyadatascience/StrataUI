import Foundation
import TepCore
import Testing

@Suite("Vector Drawing (Canvas, Path, GraphicsContext) & Rich Media (Image, AsyncImage)")
@MainActor
struct CanvasAndRichMediaTests {
    @Test("Canvas + GraphicsContext + Path emit a Codable vector draw command list")
    func canvasDrawListAndCodableRoundTrip() throws {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        let view = Canvas(opaque: true) { context, size in
            context.clip(to: CGRect(x: 0, y: 0, width: size.width, height: size.height))

            var plotLine = Path()
            plotLine.addLines([
                CGPoint(x: 0, y: size.height),
                CGPoint(x: size.width * 0.5, y: size.height * 0.25),
                CGPoint(x: size.width, y: 0),
            ])
            context.stroke(
                plotLine,
                with: .color(.blue),
                style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [4, 2])
            )

            var badge = Path()
            badge.addArc(
                center: LayoutPoint(x: 20, y: 20),
                radius: 10,
                startAngle: .degrees(0),
                endAngle: .degrees(360),
                clockwise: false
            )
            badge.closeSubpath()
            context.opacity = 0.5
            context.fill(badge, with: .color(.green))
            context.draw(Text("Peak"), at: LayoutPoint(x: 24, y: 12), color: .primary, fontSize: 12)
        }
        .frame(width: 400, height: 240)

        reconciler.mount(view)

        let canvas = backend.findWidgets(where: { $0.descriptor.kind == .canvas }).first
        #expect(canvas != nil)
        #expect(canvas?.descriptor.properties.isOn == true)

        let commands = canvas?.descriptor.properties.canvasCommands ?? []
        #expect(commands.count == 4)

        // Verify Codable JSON round-trip (used by WinUI 3 & Jetpack Compose wire protocols)
        let encoded = try JSONEncoder().encode(commands)
        let decoded = try JSONDecoder().decode([CanvasDrawCommand].self, from: encoded)
        #expect(decoded == commands)

        if case .stroke(let elements, _, let lineWidth, let dash, let ends) = commands[1] {
            #expect(elements.count == 3)
            #expect(lineWidth == 2.5)
            #expect(dash == [4, 2])
            #expect(ends?.cap == .round && ends?.join == .miter)
        } else {
            Issue.record("Expected stroke command at index 1")
        }

        if case .fill(_, let fillColor) = commands[2] {
            #expect(abs(fillColor.opacity - 0.5) < 0.001)
        } else {
            Issue.record("Expected fill command at index 2")
        }
    }

    @Test("Image supports system symbols, named assets, file paths, raw Data, and resizable contentMode")
    func richImageSources() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        let pngHeader = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        reconciler.mount(
            VStack {
                Image(systemName: "star.fill")
                Image("app-logo").resizable().aspectRatio(contentMode: .fit)
                Image(filePath: "/tmp/chart.png").resizable().aspectRatio(contentMode: .fill)
                Image(data: pngHeader)
            }
        )

        let images = backend.findWidgets(where: { $0.descriptor.kind == .image })
        #expect(images.count == 4)
        #expect(images[0].descriptor.properties.imageSource == .systemSymbol("star.fill"))
        #expect(images[1].descriptor.properties.imageSource == .named("app-logo"))
        #expect(images[1].descriptor.properties.isOn == true)
        #expect(images[1].descriptor.properties.imageContentMode == "fit")
        #expect(images[2].descriptor.properties.imageSource == .filePath("/tmp/chart.png"))
        #expect(images[2].descriptor.properties.imageContentMode == "fill")
        if case .data(let count, _) = images[3].descriptor.properties.imageSource {
            #expect(count == 8)
        } else {
            Issue.record("Expected .data imageSource")
        }
    }

    private struct MockImageLoader: ImageLoader {
        let responses: [String: Data]

        func loadData(from url: URL) async throws -> Data {
            if let data = responses[url.absoluteString] {
                return data
            }
            throw ImageLoaderError.invalidResponse
        }
    }

    @Test("AsyncImage transitions from placeholder to success and handles failure phases")
    func asyncImageLifecyclePhases() async {
        let okURL = URL(string: "https://example.com/ok.png")!
        let badURL = URL(string: "https://example.com/missing.png")!
        let loader = MockImageLoader(responses: [okURL.absoluteString: Data([1, 2, 3, 4])])

        var env = EnvironmentValues()
        env.imageLoader = loader

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend, environment: env)

        reconciler.mount(
            VStack {
                AsyncImage(url: okURL) { image in
                    image.resizable().aspectRatio(contentMode: .fit)
                } placeholder: {
                    Text("Loading...")
                }

                AsyncImage(url: badURL) { phase in
                    switch phase {
                    case .empty:
                        Text("Pending")
                    case .success(let img):
                        img
                    case .failure:
                        Text("Failed to load")
                    }
                }
            }
        )

        for _ in 0..<100 {
            reconciler.flushIfNeeded()
            let loaded = backend.findWidgets(where: { $0.descriptor.kind == .image })
            let failed = backend.findWidgets(where: { $0.descriptor.properties.text == "Failed to load" })
            if loaded.count == 1 && failed.count == 1 {
                break
            }
            try? await Task.sleep(for: .milliseconds(10))
        }
        reconciler.flushIfNeeded()

        let loadedImages = backend.findWidgets(where: { $0.descriptor.kind == .image })
        #expect(loadedImages.count == 1)
        #expect(loadedImages.first?.descriptor.properties.imageContentMode == "fit")
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Loading..." }).isEmpty)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Failed to load" }).count == 1)
    }
}
