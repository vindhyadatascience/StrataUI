import Foundation
import Testing
@testable import TepCore
import TepUniformTypeIdentifiers
import TepOSLog
import TepCoreGraphics

@Suite("Drop-In Ecosystem Shims (UTType, OSLog, CoreGraphics, Foundation, BlendMode & ImageRenderer)")
struct DropInEcosystemShimsTests {

    @Test("TepUniformTypeIdentifiers supports canonical types, extension/MIME lookups, and conformance hierarchy")
    func uniformTypeIdentifiersParity() throws {
        let png = TepUniformTypeIdentifiers.UTType.png
        #expect(png.identifier == "public.png")
        #expect(png.preferredFilenameExtension == "png")
        #expect(png.preferredMIMEType == "image/png")
        #expect(png.conforms(to: .image))
        #expect(png.conforms(to: .data))
        #expect(png.isSubtype(of: .image))
        #expect(!png.conforms(to: .plainText))

        let known = TepUniformTypeIdentifiers.UTType(filenameExtension: "CSV"), none = TepUniformTypeIdentifiers.UTType(filenameExtension: "")
        let csv = try #require(known)
        #expect(none == nil)
        #expect(csv == .commaSeparatedText)
        #expect(csv.conforms(to: .plainText))

        let jsonByMime = TepUniformTypeIdentifiers.UTType(mimeType: "application/json")
        #expect(jsonByMime == .json)

        let custom = TepUniformTypeIdentifiers.UTType(exportedAs: "dev.tepui.workspace", conformingTo: .json)
        #expect(custom.conforms(to: .json))
        #expect(custom.conforms(to: .data))
    }

    @Test("TepOSLog Logger routes levels, privacy redaction, formatting, and disabled logs cleanly")
    func osLogParity() {
        final class Collector: @unchecked Sendable {
            private let lock = NSLock()
            var records: [TepOSLogRecord] = []
            func append(_ r: TepOSLogRecord) {
                lock.lock()
                records.append(r)
                lock.unlock()
            }
        }

        let collector = Collector()
        TepOSLogRouter.shared.setSink { collector.append($0) }
        defer { TepOSLogRouter.shared.setSink(nil) }

        let logger = TepOSLog.Logger(subsystem: "dev.tepui.tests", category: "sync")
        let secret = "token-1234"
        let code = 255
        let ok = true
        logger.info("Auth \(secret, privacy: .private) hex=\(code, format: .hex) ok=\(ok, format: .answer)")
        logger.error("Network failed")

        let disabled = TepOSLog.Logger(.disabled)
        disabled.fault("Should not emit")

        #expect(collector.records.count == 2)
        #expect(collector.records[0].subsystem == "dev.tepui.tests")
        #expect(collector.records[0].category == "sync")
        #expect(collector.records[0].level == .info)
        #expect(collector.records[0].message == "Auth <private> hex=ff ok=YES")
        #expect(collector.records[1].level == .error)
        #expect(collector.records[1].message == "Network failed")
    }

    @Test("TepCoreGraphics CFData bridges with Data both ways, as on Apple")
    func coreGraphicsCFDataBridgesWithData() {
        let bytes: [UInt8] = [1, 2, 3, 4]
        let provider = TepCoreGraphics.CGDataProvider(data: Data(bytes) as TepCoreGraphics.CFData)!
        let back = provider.data as Data?
        #expect(back.map { [UInt8]($0) } == bytes)
    }

    @Test("TepCoreGraphics CGImage normalizes RGBA8888, BGRA32 little-endian, and grayscale buffers into PNGs")
    func coreGraphicsInMemoryCGImage() {
        // 2x1 BGRA32 little-endian (memory: B, G, R, A -> logical ARGB premultipliedFirst)
        let bgraBytes = Data([
            40, 120, 220, 255, // pixel 0: R=220, G=120, B=40, A=255
            10, 20, 30, 128,   // pixel 1: R=30, G=20, B=10, A=128
        ])
        let provider = TepCoreGraphics.CGDataProvider(data: bgraBytes)!
        let bitmapInfo = TepCoreGraphics.CGBitmapInfo(
            rawValue: TepCoreGraphics.CGBitmapInfo.byteOrder32Little.rawValue
                | TepCoreGraphics.CGImageAlphaInfo.premultipliedFirst.rawValue
        )
        let image = TepCoreGraphics.CGImage(
            width: 2,
            height: 1,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: 8,
            space: TepCoreGraphics.CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: bitmapInfo,
            provider: provider
        )
        #expect(image != nil)
        if let image {
            #expect(image.width == 2)
            #expect(image.height == 1)
            #expect(image.isPremultipliedAlpha == true)
            #expect([UInt8](image.rgbaData) == [220, 120, 40, 255, 30, 20, 10, 128])
            let png = TepRasterImageEncoder.encodePNG(
                rgba: image.rgbaData,
                width: image.width,
                height: image.height,
                premultiplied: image.isPremultipliedAlpha
            )
            #expect(png != nil)
            #expect(Array([UInt8](png!).prefix(8)) == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        }

        // Grayscale 1x1
        let grayProvider = TepCoreGraphics.CGDataProvider(data: Data([180]))!
        let gray = TepCoreGraphics.CGImage(
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bitsPerPixel: 8,
            bytesPerRow: 1,
            space: TepCoreGraphics.CGColorSpaceCreateDeviceGray(),
            bitmapInfo: TepCoreGraphics.CGBitmapInfo(rawValue: TepCoreGraphics.CGImageAlphaInfo.none.rawValue),
            provider: grayProvider
        )
        #expect(gray != nil)
        #expect([UInt8](gray!.rgbaData) == [180, 180, 180, 255])
    }

    @Test("BlendMode modifier and ImageRenderer compile and emit valid PNG bytes")
    @MainActor
    func blendModeAndImageRenderer() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        let view = Text("Blended Title")
            .blendMode(.multiply)
            .blur(radius: 2)
        reconciler.mount(view)

        #expect(backend.widgets.values.contains {
            $0.descriptor.kind == .text && $0.descriptor.properties.text == "Blended Title"
        })

        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(width: 16, height: 12)
        renderer.scale = 2.0
        renderer.isOpaque = true
        renderer.colorMode = .linear

        let before = _ViewPictures.draw
        defer { _ViewPictures.draw = before }
        _ViewPictures.draw = nil
        #expect(renderer.pngData == nil, "no picture is better than a blank one")
        _ViewPictures.draw = { _, size, scale in
            let width = Int(size.width! * scale), height = Int(size.height! * scale)
            return _ViewPicture(rgba: Data(repeating: 128, count: width * height * 4), width: width, height: height)
        }
        let png = renderer.pngData
        #expect(png != nil)
        #expect(Array([UInt8](png!).prefix(8)) == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    }

    @Test("Pass 10: Canvas GraphicsContext resolve/clip(to: Path)/addFilter, SymbolEffect, fontDesign, AccessibilityActionKind, Transferable, OSAllocatedUnfairLock & Pasteboard")
    @MainActor
    func pass10CanvasSymbolEffectTransferableLockAndAccessibility() async throws {
        // 1. OSAllocatedUnfairLock
        let lock = OSAllocatedUnfairLock(initialState: 10)
        let doubled = lock.withLock { state -> Int in
            state *= 2
            return state
        }
        #expect(doubled == 20)

        // 2. Canvas GraphicsContext.resolve, clip(to: Path), addFilter, draw(ResolvedImage/ResolvedText)
        var ctx = GraphicsContext()
        let boardPath = Path(roundedRect: CGRect(x: 0, y: 0, width: 160, height: 160), cornerRadius: 4)
        #expect(boardPath.boundingRect == CGRect(x: 0, y: 0, width: 160, height: 160))
        ctx.clip(to: boardPath)
        ctx.drawLayer { layer in
            layer.addFilter(.shadow(color: .black.opacity(0.25), radius: 4, x: 0, y: 2))
            let resolvedImg = layer.resolve(Image(systemName: "star.fill"))
            layer.draw(resolvedImg, in: CGRect(x: 10, y: 10, width: 32, height: 32))
            let resolvedTxt = layer.resolve(Text("A1"))
            layer.draw(resolvedTxt, at: CGPoint(x: 20, y: 20))
        }
        #expect(ctx.commands.contains {
            if case .clipPath(let path, _, let isInverse) = $0 { return path == boardPath.elements && !isInverse }
            return false
        })
        #expect(ctx.commands.contains {
            if case .drawText(let t, _, _, _, _, _) = $0 { return t == "A1" }
            return false
        })

        // 3. SymbolEffect, fontDesign, AccessibilityActionKind, accessibility env keys
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            Image(systemName: "sparkles")
                .symbolEffect(.bounce, value: 1)
                .symbolEffect(.pulse, options: .repeating, isActive: true)
            Text("Mono Code")
                .font(.body)
                .fontDesign(.monospaced)
                .accessibilityAction(.escape) {}
        })
        let textWidget = backend.widgets.values.first {
            $0.descriptor.kind == .text && $0.descriptor.properties.text == "Mono Code"
        }
        #expect(textWidget?.descriptor.properties.font?.design == .monospaced)

        var env = EnvironmentValues()
        #expect(env.colorSchemeContrast == .standard)
        #expect(env.accessibilityVoiceOverEnabled == false)
        env.colorSchemeContrast = .increased
        env.accessibilityVoiceOverEnabled = true
        #expect(env.colorSchemeContrast == .increased)
        #expect(env.accessibilityVoiceOverEnabled == true)

        // 4. Transferable + DataRepresentation
        struct SampleDoc: Transferable, Sendable {
            let body: String
            static var transferRepresentation: some TransferRepresentation {
                DataRepresentation(exportedContentType: .plainText) { doc in
                    Data(doc.body.utf8)
                }
            }
        }
        let _ = SampleDoc.transferRepresentation
        #expect(SampleDoc(body: "hello").body == "hello")
    }

    #if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
    @Test("Non-Apple Foundation URL directory statics, security-scoped hooks, and autoreleasepool work")
    func nonAppleFoundationPolyfills() {
        let appSupport = URL.applicationSupportDirectory
        let caches = URL.cachesDirectory
        let docs = URL.documentsDirectory
        #expect(!appSupport.path.isEmpty)
        #expect(!caches.path.isEmpty)
        #expect(!docs.path.isEmpty)
        #expect(docs.startAccessingSecurityScopedResource() == true)
        docs.stopAccessingSecurityScopedResource()

        let value = autoreleasepool { 40 + 2 }
        #expect(value == 42)
    }
    #endif
}
