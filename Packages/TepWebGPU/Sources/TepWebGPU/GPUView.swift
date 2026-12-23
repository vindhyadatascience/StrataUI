import CWebGPU
import Foundation
#if canImport(QuartzCore)
import QuartzCore
import SwiftUI
#else
import TepUI
#endif
#if os(Linux)
import TepGTK
#endif

/// Shows what a renderer draws with WebGPU. It takes the room that it is offered.
///
///     GPUView(TriangleRenderer.self, scene: speed)
///         .frame(width: 300, height: 300)
///
/// On Android other views can lie over it, but not under it, and its corners can't be rounded.
@MainActor
public struct GPUView<Renderer: GPURenderer>: View {
    private let scene: Renderer.Scene
    private let isPaused: Bool
    @State private var content: GPUContent

    /// - Parameters:
    ///   - scene: What the renderer gets with every frame.
    ///   - isPaused: Whether time stands still. It is still drawn again for a new scene or size.
    ///   - onFailure: Told if there is no graphics processor to draw with, or if the renderer can't be made.
    public init(
        _ renderer: Renderer.Type, scene: Renderer.Scene, isPaused: Bool = false, onFailure: (@MainActor @Sendable (any Error) -> Void)? = nil
    ) {
        self.scene = scene
        self.isPaused = isPaused
        _content = State(initialValue: GPUContent(renderer, scene: scene, onFailure: onFailure))
    }

    public init(_ renderer: Renderer.Type, isPaused: Bool = false, onFailure: (@MainActor @Sendable (any Error) -> Void)? = nil)
    where Renderer.Scene == Void {
        self.init(renderer, scene: (), isPaused: isPaused, onFailure: onFailure)
    }

    public var body: some View { GPUHost(content: content, scene: scene, isPaused: isPaused) }
}

#if canImport(QuartzCore)
/// Starts and stops drawing as the view comes and goes.
@MainActor
private final class GPULayerDriver {
    let layer = CAMetalLayer()
    let content: GPUContent
    private var surface: GPUSurface?

    init(_ content: GPUContent) { self.content = content }

    func setShown(_ shown: Bool) {
        if shown, surface == nil {
            surface = GPUSurface(layer: layer, content: content)
        } else if !shown {
            surface?.stop()
            surface = nil
        }
    }

    /// SwiftUI has removed the view, but it or AppKit can hold on to it for longer.
    func end() {
        setShown(false)
        content.end()
    }

    func resize(_ size: CGSize, scale: CGFloat) {
        layer.contentsScale = scale
        surface?.resize(width: Int((size.width * scale).rounded()), height: Int((size.height * scale).rounded()))
    }
}
#endif

#if os(macOS)
private final class GPULayerView: NSView {
    let driver: GPULayerDriver

    init(_ content: GPUContent) {
        driver = GPULayerDriver(content)
        super.init(frame: .zero)
        layer = driver.layer
        wantsLayer = true
    }

    required init?(coder: NSCoder) { nil }

    private func resize() { driver.resize(bounds.size, scale: window?.backingScaleFactor ?? 1) }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        driver.setShown(window != nil)
        guard let window else { return }
        NotificationCenter.default.addObserver(
            self, selector: #selector(occlusionChanged), name: NSWindow.didChangeOcclusionStateNotification, object: window)
        resize()
        occlusionChanged()
    }

    /// Nobody sees what is drawn in a window that others cover.
    @objc private func occlusionChanged() { driver.content.setHidden(window?.occlusionState.contains(.visible) == false) }

    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        resize()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        resize()
    }
}

private struct GPUHost: NSViewRepresentable {
    let content: GPUContent, scene: any Sendable, isPaused: Bool

    func makeNSView(context: Context) -> GPULayerView { GPULayerView(content) }
    func updateNSView(_ view: GPULayerView, context: Context) { content.update(scene: scene, isPaused: isPaused) }
    static func dismantleNSView(_ view: GPULayerView, coordinator: Void) { view.driver.end() }
}
#elseif os(iOS)
private final class GPULayerView: UIView {
    let driver: GPULayerDriver

    init(_ content: GPUContent) {
        driver = GPULayerDriver(content)
        super.init(frame: .zero)
        layer.addSublayer(driver.layer)
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(left), name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(returned), name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    required init?(coder: NSCoder) { nil }

    // iOS ends an app that draws in the background.
    @objc private func left() { driver.setShown(false) }
    @objc private func returned() {
        driver.setShown(window != nil)
        setNeedsLayout()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        driver.setShown(window != nil)
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        driver.layer.frame = bounds
        CATransaction.commit()
        driver.resize(bounds.size, scale: window?.screen.scale ?? 1)
    }
}

private struct GPUHost: UIViewRepresentable {
    let content: GPUContent, scene: any Sendable, isPaused: Bool

    func makeUIView(context: Context) -> GPULayerView { GPULayerView(content) }
    func updateUIView(_ view: GPULayerView, context: Context) { content.update(scene: scene, isPaused: isPaused) }
    static func dismantleUIView(_ view: GPULayerView, coordinator: Void) { view.driver.end() }
}
#else
private struct GPUHost: TepNativeViewRepresentable {
    let content: GPUContent, scene: any Sendable, isPaused: Bool

    var nativeViewTypeName: String { "TepSurface" }
    var nativeViewData: [String: String] { ["content": "\(content.id)"] }

    func makeNativeView(context: TepNativeViewContext<Void>) -> AnyObject {
        #if os(Linux)
        return GPUPicture(content)
        #else
        return content
        #endif
    }

    func updateNativeView(_ view: AnyObject, context: TepNativeViewContext<Void>) { content.update(scene: scene, isPaused: isPaused) }
}
#endif

#if os(Linux)
/// Shows a content in a GtkPicture. GTK can't show a window of Vulkan among its widgets, so every
/// frame is drawn off screen and copied.
@MainActor
private final class GPUPicture: TepGTKWidget {
    private(set) var gtkWidget: UnsafeMutableRawPointer
    private let picture: Picture

    init(_ content: GPUContent) {
        picture = Picture(content)
        // The widget keeps the picture until it goes itself.
        gtkWidget = gpu_picture_new({ widget, data in
            MainActor.assumeIsolated { Unmanaged<Picture>.fromOpaque(data!).takeUnretainedValue().tick(widget) }
        }, Unmanaged.passRetained(picture).toOpaque(), { Unmanaged<Picture>.fromOpaque($0!).release() })
    }

    @MainActor
    private final class Picture {
        private let content: GPUContent
        private var target: OffscreenTarget?
        private var hasFailed = false

        init(_ content: GPUContent) { self.content = content }

        func tick(_ widget: UnsafeMutableRawPointer) {
            var width: Int32 = 0, height: Int32 = 0
            gpu_picture_size(widget, &width, &height)
            let sizeChanged = target?.width != Int(width) || target?.height != Int(height)
            guard width > 0, height > 0, !hasFailed, content.needsFrame(sizeChanged: sizeChanged) else { return }
            do {
                let gpu = try content.kept?.gpu ?? GPUDevice()
                let draw = try content.renderer(on: gpu, format: OffscreenTarget.format)
                if sizeChanged { target = OffscreenTarget(gpu: gpu, width: Int(width), height: Int(height)) }
                guard let target else { return }
                _ = target.frame(of: content, draw) { gpu_picture_show(widget, $0.baseAddress!, width, height, target.bytesPerRow) }
            } catch {
                hasFailed = true
                content.fail(error)
            }
        }
    }
}
#endif
