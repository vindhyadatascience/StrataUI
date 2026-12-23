@_exported import CWebGPU
import Foundation

/// Draws what a `GPUView` shows. Only one thread uses it at a time, but not the main one on most platforms.
/// It lasts as long as the view, also when Android or iOS takes the window away while the app is in the background.
public protocol GPURenderer {
    /// What the view tells the renderer to show, such as a camera or a color.
    associatedtype Scene: Sendable = Void

    init(gpu: GPUDevice, format: WGPUTextureFormat) throws
    mutating func draw(_ scene: Scene, in frame: GPUFrame)
}

/// One picture to draw.
public struct GPUFrame {
    public let gpu: GPUDevice
    /// What to draw on.
    public let view: WGPUTextureView
    /// In pixels.
    public let width: Int, height: Int
    /// Seconds since the first frame, without the time that the view was paused.
    public let time: Double
    /// Seconds since the frame before.
    public let elapsed: Double

    /// Draws on the frame, which is first filled with `color`.
    public func render(clear color: WGPUColor = WGPUColor(r: 0, g: 0, b: 0, a: 1), _ body: (WGPURenderPassEncoder) -> Void) {
        let encoder = wgpuDeviceCreateCommandEncoder(gpu.device, nil)
        defer { wgpuCommandEncoderRelease(encoder) }
        var target = WGPURenderPassColorAttachment()
        target.view = view
        target.depthSlice = .max // WGPU_DEPTH_SLICE_UNDEFINED
        target.loadOp = WGPULoadOp_Clear
        target.storeOp = WGPUStoreOp_Store
        target.clearValue = color
        let pass = withUnsafePointer(to: &target) { target in
            var descriptor = WGPURenderPassDescriptor()
            descriptor.colorAttachmentCount = 1
            descriptor.colorAttachments = target
            return wgpuCommandEncoderBeginRenderPass(encoder, &descriptor)
        }
        guard let pass else { return }
        body(pass)
        wgpuRenderPassEncoderEnd(pass)
        wgpuRenderPassEncoderRelease(pass)
        gpu.submit(wgpuCommandEncoderFinish(encoder, nil))
    }
}

/// The scene of a view, whether it moves, and how to make its renderer. Any thread may use it.
final class GPUContent: @unchecked Sendable {
    typealias Draw = (GPUFrame) -> Void
    private static let lock = NSLock()
    nonisolated(unsafe) private static var all: [Int: Weak] = [:]
    nonisolated(unsafe) private static var last = 0
    private struct Weak { weak var content: GPUContent? }

    /// By which Android finds it.
    let id: Int
    private let state = NSCondition()
    private var scene: any Sendable
    private var isPaused = false, isHidden = false, stops = false, isStale = true
    private let make: @Sendable (GPUContent, GPUDevice, WGPUTextureFormat) throws -> Draw
    private let onFailure: (@MainActor @Sendable (any Error) -> Void)?
    private var clock = 0.0, last: Double?

    init<R: GPURenderer>(_: R.Type, scene: R.Scene, onFailure: (@MainActor @Sendable (any Error) -> Void)?) {
        self.scene = scene
        self.onFailure = onFailure
        make = { content, gpu, format in
            var renderer = try R(gpu: gpu, format: format)
            return { [unowned content] frame in
                // `update` only gets scenes of this type.
                guard let scene = content.state.withLock({ content.scene }) as? R.Scene else { return }
                renderer.draw(scene, in: frame)
            }
        }
        id = Self.lock.withLock { Self.last += 1; return Self.last }
        Self.lock.withLock { Self.all[id] = Weak(content: self) }
    }

    deinit { Self.lock.withLock { Self.all[id] = nil } }

    static func with(id: Int) -> GPUContent? { lock.withLock { all[id]?.content } }

    func update(scene: any Sendable, isPaused: Bool) {
        state.withLock {
            self.scene = scene
            if isPaused, !self.isPaused { last = nil }
            self.isPaused = isPaused
            isStale = true
            state.broadcast()
        }
    }

    /// It must be drawn again, even while paused.
    func redraw() { state.withLock { isStale = true; state.broadcast() } }

    func setHidden(_ hidden: Bool) {
        state.withLock {
            if hidden { last = nil }
            isHidden = hidden
            isStale = true
            state.broadcast()
        }
    }

    func setStops(_ stops: Bool) { state.withLock { self.stops = stops; state.broadcast() } }

    /// Waits until there is a frame to draw. False when it is over.
    func waitForFrame() -> Bool {
        state.withLock {
            while !stops, isHidden || (isPaused && !isStale) { state.wait() }
            isStale = false
            return !stops
        }
    }

    /// The same without waiting, for a host that asks before every frame of its own.
    func needsFrame(sizeChanged: Bool) -> Bool {
        state.withLock {
            guard !isPaused || isStale || sizeChanged else { return false }
            isStale = false
            return true
        }
    }

    /// The renderer, from the first time on. Only for the thread that draws.
    private(set) var kept: (gpu: GPUDevice, format: WGPUTextureFormat, draw: Draw)?

    func renderer(on gpu: GPUDevice, format: WGPUTextureFormat) throws -> Draw {
        if let kept, kept.gpu === gpu, kept.format == format { return kept.draw }
        kept = nil
        let draw = try make(self, gpu, format)
        kept = (gpu, format, draw)
        return draw
    }

    /// The view is gone. Not while a thread draws.
    func end() { kept = nil }

    func frame(on gpu: GPUDevice, view: WGPUTextureView, width: Int, height: Int) -> GPUFrame {
        let (time, elapsed) = state.withLock {
            let now = ProcessInfo.processInfo.systemUptime
            let elapsed = isPaused ? 0 : now - (last ?? now)
            last = isPaused ? nil : now
            clock += elapsed
            return (clock, elapsed)
        }
        return GPUFrame(gpu: gpu, view: view, width: width, height: height, time: time, elapsed: elapsed)
    }

    func fail(_ error: any Error) {
        logGPU("\(error)")
        if let onFailure { Task { @MainActor in onFailure(error) } }
    }
}

func logGPU(_ text: String) {
    #if os(Android)
    gpu_log(text)
    #else
    FileHandle.standardError.write(Data("TepWebGPU: \(text)\n".utf8))
    #endif
}
