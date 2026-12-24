#if os(Android) || canImport(QuartzCore)
import CWebGPU
import Foundation
#if canImport(QuartzCore)
import QuartzCore
#endif

/// Draws on a window of Android or a layer of Metal, on a thread of its own, at the pace of the screen.
final class GPUSurface: @unchecked Sendable {
    #if os(Android)
    private let window: UnsafeMutableRawPointer // An ANativeWindow.
    #else
    private let window: CAMetalLayer
    private let sizeLock = NSLock()
    private var layerSize = (width: 0, height: 0)
    #endif
    let content: GPUContent
    private let done = DispatchSemaphore(value: 0)

    #if os(Android)
    init(window: UnsafeMutableRawPointer, content: GPUContent) {
        self.window = window
        self.content = content
        start()
    }

    private var size: (width: Int, height: Int) { (Int(gpu_window_width(window)), Int(gpu_window_height(window))) }
    #else
    init(layer: CAMetalLayer, content: GPUContent) {
        window = layer
        self.content = content
        start()
    }

    private var size: (width: Int, height: Int) { sizeLock.withLock { layerSize } }

    func resize(width: Int, height: Int) {
        let changed = sizeLock.withLock {
            defer { layerSize = (width, height) }
            return layerSize != (width, height)
        }
        if changed { content.redraw() }
    }
    #endif

    private func start() {
        content.setStops(false)
        content.redraw()
        let thread = Thread { [self] in
            do { try run() } catch { content.fail(error) }
            done.signal()
        }
        thread.name = "GPUView"
        thread.start()
    }

    /// Nothing draws on the window any more when this returns.
    func stop() {
        content.setStops(true)
        done.wait()
        #if os(Android)
        gpu_window_release(window)
        #endif
    }

    private func makeSurface(_ instance: WGPUInstance) throws -> WGPUSurface {
        #if os(Android)
        var source = WGPUSurfaceSourceAndroidNativeWindow()
        source.chain.sType = WGPUSType_SurfaceSourceAndroidNativeWindow
        source.window = window
        #else
        var source = WGPUSurfaceSourceMetalLayer()
        source.chain.sType = WGPUSType_SurfaceSourceMetalLayer
        source.layer = Unmanaged.passUnretained(window).toOpaque()
        #endif
        let surface: WGPUSurface? = withUnsafeMutablePointer(to: &source) { pointer in
            pointer.withMemoryRebound(to: WGPUChainedStruct.self, capacity: 1) { chain in
                var descriptor = WGPUSurfaceDescriptor()
                descriptor.nextInChain = chain
                return wgpuInstanceCreateSurface(instance, &descriptor)
            }
        }
        guard let surface else { throw GPUError("WebGPU can't draw on the window") }
        return surface
    }

    private func run() throws {
        let instance = try content.kept?.gpu.instance ?? GPUDevice.makeInstance()
        let surface = try makeSurface(instance)
        defer { wgpuSurfaceRelease(surface) }
        let gpu = try content.kept?.gpu ?? GPUDevice(instance: instance, surface: surface)
        var capabilities = WGPUSurfaceCapabilities()
        _ = wgpuSurfaceGetCapabilities(surface, gpu.adapter, &capabilities)
        let formats = Array(UnsafeBufferPointer(start: capabilities.formats, count: capabilities.formatCount))
        wgpuSurfaceCapabilitiesFreeMembers(capabilities)
        // Without a gamma of its own, so that colors are the same everywhere.
        guard let format = formats.first(where: { $0 == content.kept?.format }) ?? formats.first(where: { $0 == WGPUTextureFormat_RGBA8Unorm || $0 == WGPUTextureFormat_BGRA8Unorm }) ?? formats.first
        else { throw GPUError("the window has no format to draw in") }
        logGPU("draws with \(gpu.name)")
        let draw = try content.renderer(on: gpu, format: format)
        var configured = (width: 0, height: 0)
        defer { if configured.width > 0 { wgpuSurfaceUnconfigure(surface) } }
        func configure(_ size: (width: Int, height: Int)) {
            var settings = WGPUSurfaceConfiguration()
            settings.device = gpu.device
            settings.format = format
            settings.usage = WGPUTextureUsage_RenderAttachment
            settings.width = UInt32(size.width)
            settings.height = UInt32(size.height)
            settings.presentMode = WGPUPresentMode_Fifo // Waits for the screen.
            wgpuSurfaceConfigure(surface, &settings)
            configured = size
        }
        while content.waitForFrame() {
            let size = size
            guard size.width > 0, size.height > 0 else {
                Thread.sleep(forTimeInterval: 0.01)
                content.redraw()
                continue
            }
            if size != configured { configure(size) }
            #if canImport(QuartzCore)
            autoreleasepool { present() }
            #else
            present()
            #endif
            func present() {
                var current = WGPUSurfaceTexture()
                wgpuSurfaceGetCurrentTexture(surface, &current)
                guard let texture = current.texture, let view = wgpuTextureCreateView(texture, nil),
                      current.status == WGPUSurfaceGetCurrentTextureStatus_SuccessOptimal || current.status == WGPUSurfaceGetCurrentTextureStatus_SuccessSuboptimal
                else {
                    if let texture = current.texture { wgpuTextureRelease(texture) }
                    Thread.sleep(forTimeInterval: 0.01)
                    configure(size)
                    content.redraw()
                    return
                }
                draw(content.frame(on: gpu, view: view, width: size.width, height: size.height))
                _ = wgpuSurfacePresent(surface)
                wgpuTextureViewRelease(view)
                wgpuTextureRelease(texture)
            }
        }
    }
}

#if os(Android)
// TepUI's `TepSurface` calls these, by name.

@_cdecl("tepui_surface_start")
public func _tepuiSurfaceStart(_ content: Int64, _ window: UnsafeMutableRawPointer) -> Int64 {
    guard let content = GPUContent.with(id: Int(content)) else {
        gpu_window_release(window)
        return 0
    }
    return Int64(Int(bitPattern: Unmanaged.passRetained(GPUSurface(window: window, content: content)).toOpaque()))
}

@_cdecl("tepui_surface_resize")
public func _tepuiSurfaceResize(_ surface: Int64) {
    guard let pointer = UnsafeMutableRawPointer(bitPattern: Int(surface)) else { return }
    Unmanaged<GPUSurface>.fromOpaque(pointer).takeUnretainedValue().content.redraw()
}

@_cdecl("tepui_surface_stop")
public func _tepuiSurfaceStop(_ surface: Int64) {
    guard let pointer = UnsafeMutableRawPointer(bitPattern: Int(surface)) else { return }
    Unmanaged<GPUSurface>.fromOpaque(pointer).takeRetainedValue().stop()
}
#endif
#endif
