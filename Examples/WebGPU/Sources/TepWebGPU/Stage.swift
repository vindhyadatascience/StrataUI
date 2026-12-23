import CWebGPU
import Foundation

/// What one view draws, and how fast its time runs. Any thread may use it.
public final class GPUStage: @unchecked Sendable {
    public typealias Make = @Sendable (GPUDevice, WGPUTextureFormat) throws -> any GPURenderer
    private static let lock = NSLock()
    nonisolated(unsafe) private static var all: [Int: Weak] = [:]
    nonisolated(unsafe) private static var last = 0
    private struct Weak { weak var stage: GPUStage? }

    /// By which the Kotlin view finds it.
    public let id: Int
    public let make: Make
    private let lock = NSLock()
    private var speedNow = 1.0, time = 0.0, since = ProcessInfo.processInfo.systemUptime
    private var frames = 0, statStart = ProcessInfo.processInfo.systemUptime

    public init(_ make: @escaping Make) {
        self.make = make
        id = Self.lock.withLock { Self.last += 1; return Self.last }
        Self.lock.withLock { Self.all[id] = Weak(stage: self) }
    }

    deinit { Self.lock.withLock { Self.all[id] = nil } }

    public static func with(id: Int) -> GPUStage? { lock.withLock { all[id]?.stage } }

    public var speed: Double {
        get { lock.withLock { speedNow } }
        set { lock.withLock { advance(); speedNow = newValue } }
    }

    private func advance() {
        let now = ProcessInfo.processInfo.systemUptime
        time += (now - since) * speedNow
        since = now
    }

    func nextTime() -> Double { lock.withLock { advance(); return time } }

    /// Every two seconds: how many frames a second there were, and which graphics processor made them.
    func countFrame(_ gpu: GPUDevice, _ width: Int, _ height: Int) {
        let text: String? = lock.withLock {
            frames += 1
            let now = ProcessInfo.processInfo.systemUptime, seconds = now - statStart
            guard seconds >= 2 else { return nil }
            defer { frames = 0; statStart = now }
            return String(format: "%.1f frames a second, %dx%d, speed %.2f, ", Double(frames) / seconds, width, height, speedNow) + gpu.name
        }
        if let text { logGPU(text) }
    }
}

func logGPU(_ text: String) {
    #if os(Android)
    gpu_log(text)
    #else
    FileHandle.standardError.write(Data("GPUView: \(text)\n".utf8))
    #endif
}

#if os(Linux)
/// Shows a stage in a GtkPicture. Main thread only.
public final class GPUPicture {
    public private(set) var widget: UnsafeMutableRawPointer!
    private let stage: GPUStage
    private var gpu: GPUDevice?, renderer: (any GPURenderer)?, target: OffscreenTarget?
    private var hasFailed = false

    public init(_ stage: GPUStage) {
        self.stage = stage
        // The stage's view keeps this for as long as the widget is there.
        widget = gpu_picture_new({ _, data in
            Unmanaged<GPUPicture>.fromOpaque(data!).takeUnretainedValue().tick()
        }, Unmanaged.passUnretained(self).toOpaque())
    }

    private func tick() {
        var width: Int32 = 0, height: Int32 = 0
        gpu_picture_size(widget, &width, &height)
        guard width > 0, height > 0, !hasFailed else { return }
        do {
            let gpu = try self.gpu ?? GPUDevice()
            self.gpu = gpu
            let renderer = try self.renderer ?? stage.make(gpu, OffscreenTarget.format)
            self.renderer = renderer
            if target?.width != Int(width) || target?.height != Int(height) { target = OffscreenTarget(gpu: gpu, width: Int(width), height: Int(height)) }
            guard let target else { return }
            _ = target.frame(renderer, time: stage.nextTime()) { gpu_picture_show(widget, $0.baseAddress!, width, height, target.bytesPerRow) }
            stage.countFrame(gpu, Int(width), Int(height))
        } catch {
            hasFailed = true
            logGPU("\(error)")
        }
    }
}
#endif

#if os(Android)
/// Draws a stage on a window of Android, on a thread of its own, once for every frame of the screen.
final class GPUWindow: @unchecked Sendable {
    private let window: UnsafeMutableRawPointer
    private let stage: GPUStage
    private let lock = NSLock()
    private var stops = false
    private let done = DispatchSemaphore(value: 0)

    init(window: UnsafeMutableRawPointer, stage: GPUStage) {
        self.window = window
        self.stage = stage
        let thread = Thread { [self] in
            do { try run() } catch { logGPU("\(error)") }
            done.signal()
        }
        thread.name = "GPUView"
        thread.start()
    }

    /// Android takes the window away when this returns.
    func stop() {
        lock.withLock { stops = true }
        done.wait()
        gpu_window_release(window)
    }

    private func run() throws {
        let instance = try GPUDevice.makeInstance()
        var source = WGPUSurfaceSourceAndroidNativeWindow()
        source.chain.sType = WGPUSType_SurfaceSourceAndroidNativeWindow
        source.window = window
        let surface: WGPUSurface? = withUnsafeMutablePointer(to: &source) { pointer in
            pointer.withMemoryRebound(to: WGPUChainedStruct.self, capacity: 1) { chain in
                var descriptor = WGPUSurfaceDescriptor()
                descriptor.nextInChain = chain
                return wgpuInstanceCreateSurface(instance, &descriptor)
            }
        }
        guard let surface else { throw GPUError("can't draw on the window") }
        defer { wgpuSurfaceRelease(surface) }
        let gpu = try GPUDevice(instance: instance, surface: surface)
        var capabilities = WGPUSurfaceCapabilities()
        _ = wgpuSurfaceGetCapabilities(surface, gpu.adapter, &capabilities)
        let formats = Array(UnsafeBufferPointer(start: capabilities.formats, count: capabilities.formatCount))
        wgpuSurfaceCapabilitiesFreeMembers(capabilities)
        // Without a gamma of its own, so that colors are as on Linux.
        guard let format = formats.first(where: { $0 == WGPUTextureFormat_RGBA8Unorm || $0 == WGPUTextureFormat_BGRA8Unorm }) ?? formats.first
        else { throw GPUError("the window has no format") }
        let renderer = try stage.make(gpu, format)
        defer { wgpuSurfaceUnconfigure(surface) }
        var size = (width: 0, height: 0)
        while !lock.withLock({ stops }) {
            let now = (width: Int(gpu_window_width(window)), height: Int(gpu_window_height(window)))
            guard now.width > 0, now.height > 0 else { Thread.sleep(forTimeInterval: 0.01); continue }
            func configure() {
                var settings = WGPUSurfaceConfiguration()
                settings.device = gpu.device
                settings.format = format
                settings.usage = WGPUTextureUsage_RenderAttachment
                settings.width = UInt32(now.width)
                settings.height = UInt32(now.height)
                settings.presentMode = WGPUPresentMode_Fifo // Waits for the screen.
                wgpuSurfaceConfigure(surface, &settings)
                size = now
            }
            if now != size { configure() }
            var current = WGPUSurfaceTexture()
            wgpuSurfaceGetCurrentTexture(surface, &current)
            guard let texture = current.texture,
                  current.status == WGPUSurfaceGetCurrentTextureStatus_SuccessOptimal || current.status == WGPUSurfaceGetCurrentTextureStatus_SuccessSuboptimal
            else {
                if let texture = current.texture { wgpuTextureRelease(texture) }
                Thread.sleep(forTimeInterval: 0.01)
                configure()
                continue
            }
            let view = wgpuTextureCreateView(texture, nil)
            renderer.draw(into: view!, width: now.width, height: now.height, time: stage.nextTime())
            _ = wgpuSurfacePresent(surface)
            wgpuTextureViewRelease(view)
            wgpuTextureRelease(texture)
            stage.countFrame(gpu, now.width, now.height)
        }
    }
}

/// `GpuSurface.start` in Kotlin. Returns what `stop` takes, or 0.
@_cdecl("Java_dev_tepui_gpu_GpuSurface_start")
public func gpuSurfaceStart(_ env: UnsafeMutableRawPointer, _ object: UnsafeMutableRawPointer, _ stage: Int64, _ surface: UnsafeMutableRawPointer) -> Int64 {
    guard let stage = GPUStage.with(id: Int(stage)), let window = gpu_window_from_surface(env, surface) else { return 0 }
    return Int64(Int(bitPattern: Unmanaged.passRetained(GPUWindow(window: window, stage: stage)).toOpaque()))
}

@_cdecl("Java_dev_tepui_gpu_GpuSurface_stop")
public func gpuSurfaceStop(_ env: UnsafeMutableRawPointer, _ object: UnsafeMutableRawPointer, _ window: Int64) {
    guard let pointer = UnsafeMutableRawPointer(bitPattern: Int(window)) else { return }
    Unmanaged<GPUWindow>.fromOpaque(pointer).takeRetainedValue().stop()
}
#endif
