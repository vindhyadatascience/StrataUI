import CWebGPU
import Foundation

public struct GPUError: Error, CustomStringConvertible {
    public let description: String
    init(_ text: String) { description = text }
}

func string(_ v: WGPUStringView) -> String {
    guard let data = v.data else { return "" }
    // WGPU_STRLEN, SIZE_MAX, means that it ends with a zero.
    if v.length == Int(bitPattern: UInt.max) { return String(cString: data) }
    return String(decoding: UnsafeRawBufferPointer(start: data, count: v.length), as: UTF8.self)
}

/// Runs `body` with `text` as WebGPU wants it.
func withView<R>(_ text: String, _ body: (WGPUStringView) throws -> R) rethrows -> R {
    var text = text
    return try text.withUTF8 { bytes in
        try bytes.withMemoryRebound(to: CChar.self) { try body(WGPUStringView(data: $0.baseAddress, length: $0.count)) }
    }
}

private final class Answer<T> { var value: T?; var message = "no answer" }

/// The graphics processor. WebGPU objects may be used from any thread.
public final class GPUDevice: @unchecked Sendable {
    let instance: WGPUInstance
    let adapter: WGPUAdapter
    public let device: WGPUDevice
    public let queue: WGPUQueue
    /// Such as "llvmpipe (Vulkan)".
    public let name: String

    /// `surface`, if given, is what the device must be able to draw on.
    init(instance: WGPUInstance, surface: WGPUSurface? = nil) throws {
        self.instance = instance
        let found = Answer<WGPUAdapter>()
        var options = WGPURequestAdapterOptions()
        options.featureLevel = WGPUFeatureLevel_Core
        options.compatibleSurface = surface
        var adapterCall = WGPURequestAdapterCallbackInfo()
        adapterCall.mode = WGPUCallbackMode_AllowProcessEvents
        adapterCall.userdata1 = Unmanaged.passUnretained(found).toOpaque()
        adapterCall.callback = { _, adapter, message, data, _ in
            let found = Unmanaged<Answer<WGPUAdapter>>.fromOpaque(data!).takeUnretainedValue()
            found.value = adapter
            found.message = string(message)
        }
        _ = wgpuInstanceRequestAdapter(instance, &options, adapterCall)
        wgpuInstanceProcessEvents(instance)
        guard let adapter = found.value else { throw GPUError("no graphics processor: \(found.message)") }
        self.adapter = adapter

        let made = Answer<WGPUDevice>()
        var descriptor = WGPUDeviceDescriptor()
        descriptor.uncapturedErrorCallbackInfo.callback = { _, _, message, _, _ in print("WebGPU error: \(string(message))") }
        var deviceCall = WGPURequestDeviceCallbackInfo()
        deviceCall.mode = WGPUCallbackMode_AllowProcessEvents
        deviceCall.userdata1 = Unmanaged.passUnretained(made).toOpaque()
        deviceCall.callback = { _, device, message, data, _ in
            let made = Unmanaged<Answer<WGPUDevice>>.fromOpaque(data!).takeUnretainedValue()
            made.value = device
            made.message = string(message)
        }
        _ = wgpuAdapterRequestDevice(adapter, &descriptor, deviceCall)
        wgpuInstanceProcessEvents(instance)
        guard let device = made.value else { throw GPUError("the graphics processor can't be used: \(made.message)") }
        self.device = device
        queue = wgpuDeviceGetQueue(device)
        var info = WGPUAdapterInfo()
        _ = wgpuAdapterGetInfo(adapter, &info)
        let api = switch info.backendType {
        case WGPUBackendType_Metal: "Metal"
        case WGPUBackendType_Vulkan: "Vulkan"
        case WGPUBackendType_D3D12: "Direct3D 12"
        case WGPUBackendType_OpenGLES: "OpenGL ES"
        default: "?"
        }
        name = "\(string(info.device)) (\(api))"
        wgpuAdapterInfoFreeMembers(info)
    }

    public convenience init() throws { try self.init(instance: Self.makeInstance()) }

    static func makeInstance() throws -> WGPUInstance {
        guard let instance = wgpuCreateInstance(nil) else { throw GPUError("WebGPU doesn't start") }
        return instance
    }

    deinit {
        wgpuQueueRelease(queue)
        wgpuDeviceRelease(device)
        wgpuAdapterRelease(adapter)
        wgpuInstanceRelease(instance)
    }
}
