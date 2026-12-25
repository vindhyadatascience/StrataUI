import Foundation
import Testing
@testable import TepCore
#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(CoreGraphics)
import CoreGraphics
#else
import TepCoreGraphics
#endif

@Suite("High-Value UIKit & AppKit Drop-In Shims", .serialized)
struct UIKitAppKitShimsTests {

    #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
    @Test("UIImage parses PNG dimensions, encodes CGImage to PNG, and mounts live Image(uiImage:)")
    @MainActor
    func uiImageAndLiveSwiftUIImage() throws {
        // 4x3 opaque RGBA8888 pixel buffer -> PNG
        let rgba = Data(repeating: 0xCC, count: 4 * 3 * 4)
        let png = try #require(TepRasterImageEncoder.encodePNG(rgba: rgba, width: 4, height: 3))

        let fromData = try #require(UIImage(data: png, scale: 2.0))
        #expect(fromData.size == CGSize(width: 2, height: 1.5))
        #expect(fromData.scale == 2.0)
        #expect(fromData.pngData() == png)

        let symbolImage = try #require(UIImage(systemName: "star.fill"))
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            Image(uiImage: fromData)
            Image(uiImage: symbolImage)
        })

        let imageWidgets = backend.widgets.values.filter { $0.descriptor.kind == .image }
        #expect(imageWidgets.count == 2)
        #expect(imageWidgets.contains { $0.descriptor.properties.imageData == png })
        #expect(imageWidgets.contains { $0.descriptor.properties.systemImage == "star.fill" })
    }

    @Test("UIColor dynamic light/dark resolution, UIFont -> Font, UIEdgeInsets & UIBezierPath -> Path")
    func uiColorFontInsetsAndBezierPath() {
        let dynamic = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.1, green: 0.2, blue: 0.3, alpha: 1.0)
                : UIColor(red: 0.9, green: 0.8, blue: 0.7, alpha: 1.0)
        }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        #expect(dynamic.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)).getRed(&r, green: &g, blue: &b, alpha: &a))
        #expect(abs(r - 0.9) < 0.001)
        #expect(dynamic.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark)).getRed(&r, green: &g, blue: &b, alpha: &a))
        #expect(abs(r - 0.1) < 0.001)

        let uiFont = UIFont.monospacedSystemFont(ofSize: 15, weight: .semibold)
        let swiftFont = Font(uiFont)
        #expect(swiftFont.pointSize == 15)
        #expect(swiftFont.fontWeight == .semibold)
        #expect(swiftFont.design == .monospaced)

        let insets = EdgeInsets(UIEdgeInsets(top: 4, left: 8, bottom: 12, right: 16))
        #expect(insets == EdgeInsets(top: 4, leading: 8, bottom: 12, trailing: 16))

        let bezier = UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: 100, height: 50), byRoundingCorners: [.topLeft, .topRight], cornerRadii: CGSize(width: 8, height: 8))
        let swiftPath = Path(bezier)
        #expect(!swiftPath.isEmpty)
        #expect(swiftPath.boundingRect == CGRect(x: 0, y: 0, width: 100, height: 50))
    }

    @Test("UIKit Haptics, UIAccessibility, UIApplication.open, and UIPasteboard sync with TepCore hooks")
    @MainActor
    func uiKitHostHooksAndClipboardSync() {
        var recordedHaptics: [TepHapticEvent] = []
        let prevHaptics = TepPlatformHaptics.handler
        TepPlatformHaptics.handler = { recordedHaptics.append($0) }
        defer { TepPlatformHaptics.handler = prevHaptics }

        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.75)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        UISelectionFeedbackGenerator().selectionChanged()
        #expect(recordedHaptics == [
            .impact(style: .rigid, intensity: 0.75),
            .notification(.success),
            .selection,
        ])

        var announced: String?
        let prevPost = UIAccessibility.onPost
        UIAccessibility.onPost = { notification, arg in
            if notification == .announcement { announced = arg as? String }
        }
        defer { UIAccessibility.onPost = prevPost }
        UIAccessibility.post(notification: .announcement, argument: "Move played")
        #expect(announced == "Move played")

        var openedURL: URL?
        let prevOpener = TepPlatformURLOpener.handler
        TepPlatformURLOpener.handler = { url in
            openedURL = url
            return true
        }
        defer { TepPlatformURLOpener.handler = prevOpener }
        let target = URL(string: "https://example.com/docs")!
        UIApplication.shared.open(target)
        #expect(openedURL == target)

        // UIPasteboard.general stays synced with TepCore's InMemoryClipboard.shared
        // while no host has a clipboard of its own; a session from another test may have left one.
        let (prevRead, prevWrite) = (UIPasteboard.general.onReadString, UIPasteboard.general.onWriteString)
        (UIPasteboard.general.onReadString, UIPasteboard.general.onWriteString) = (nil, nil)
        defer { (UIPasteboard.general.onReadString, UIPasteboard.general.onWriteString) = (prevRead, prevWrite) }
        UIPasteboard.general.string = "shared-clip-value"
        #expect(InMemoryClipboard.shared.getString() == "shared-clip-value")
        InMemoryClipboard.shared.setString("updated-from-tepcore")
        #expect(UIPasteboard.general.string == "updated-from-tepcore")
    }

    @Test("A copied text expires, unless something else was copied since")
    @MainActor
    func pasteboardExpiry() async throws {
        let board = UIPasteboard() // other tests use the shared one
        final class System { var text: String?, locals: [String] = [] }
        let system = System()
        board.onReadString = { system.text }
        board.onWriteString = { system.text = $0 }
        board.onWriteLocalString = { system.text = $0; system.locals.append($0) }

        func copy(_ text: String) {
            board.setItems([["public.plain-text": text]], options: [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(0.1)])
        }
        copy("secret")
        #expect(system.text == "secret" && system.locals == ["secret"])
        for _ in 0..<200 where system.text != nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(system.text == nil)

        copy("secret")
        system.text = "copied elsewhere"
        try await Task.sleep(for: .milliseconds(400))
        #expect(system.text == "copied elsewhere")

        board.setItems([["public.plain-text": "for all"]])
        #expect(system.text == "for all" && system.locals.count == 2)
    }
    #endif

    #if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
    @Test("Non-AppKit NSColor, NSImage, NSFont, NSBezierPath, NSHapticFeedbackManager, NSWorkspace & NSPasteboard")
    @MainActor
    func appKitShimsEndToEnd() throws {
        let blended = try #require(NSColor.black.blended(withFraction: 0.5, of: .white))
        #expect(abs(blended.redComponent - 0.5) < 0.001)
        let swiftColor = Color(nsColor: .controlAccentColor)
        #expect(swiftColor.value == ColorValue.accentColor)

        let rgba = Data(repeating: 0xAA, count: 6 * 4 * 4)
        let png = try #require(TepRasterImageEncoder.encodePNG(rgba: rgba, width: 6, height: 4))
        let nsImg = try #require(NSImage(data: png))
        #expect(nsImg.size == CGSize(width: 6, height: 4))
        let rendered = Image(nsImage: nsImg)
        #expect(rendered.rawData == png)

        let nsFont = NSFont.monospacedSystemFont(ofSize: 13, weight: .bold)
        let convertedFont = Font(nsFont)
        #expect(convertedFont.pointSize == 13)
        #expect(convertedFont.fontWeight == .bold)
        #expect(convertedFont.design == .monospaced)

        let nsBezier = NSBezierPath(rect: CGRect(x: 2, y: 3, width: 40, height: 20))
        #expect(Path(nsBezier).boundingRect == CGRect(x: 2, y: 3, width: 40, height: 20))

        var recordedHaptics: [TepHapticEvent] = []
        let prevHaptics = TepPlatformHaptics.handler
        TepPlatformHaptics.handler = { recordedHaptics.append($0) }
        defer { TepPlatformHaptics.handler = prevHaptics }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        #expect(recordedHaptics == [.alignment])

        var openedURL: URL?
        let prevOpener = TepPlatformURLOpener.handler
        TepPlatformURLOpener.handler = { url in
            openedURL = url
            return true
        }
        defer { TepPlatformURLOpener.handler = prevOpener }
        let docURL = URL(string: "https://example.com/mac")!
        #expect(NSWorkspace.shared.open(docURL) == true)
        #expect(openedURL == docURL)

        // A host session of another test may still have it read the system's clipboard.
        let (prevRead, prevWrite) = (UIPasteboard.general.onReadString, UIPasteboard.general.onWriteString)
        (UIPasteboard.general.onReadString, UIPasteboard.general.onWriteString) = (nil, nil)
        defer { (UIPasteboard.general.onReadString, UIPasteboard.general.onWriteString) = (prevRead, prevWrite) }
        NSPasteboard.general.clearContents()
        #expect(NSPasteboard.general.setString("mac-clip", forType: .string) == true)
        #expect(InMemoryClipboard.shared.getString() == "mac-clip")
        #expect(NSPasteboard.general.string(forType: .string) == "mac-clip")
    }
    #endif

    #if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
    @Test("Non-Apple targets keep canImport(UIKit) and canImport(AppKit) false by default")
    func nonAppleTargetsKeepCanImportClean() {
        #if canImport(UIKit)
        let hasUIKit = true
        #else
        let hasUIKit = false
        #endif
        #if canImport(AppKit)
        let hasAppKit = true
        #else
        let hasAppKit = false
        #endif
        #expect(hasUIKit == false)
        #expect(hasAppKit == false)
    }
    #endif
}
