import CWebGPU
import Foundation

public struct GPUError: Error, CustomStringConvertible {
    public let description: String
    public init(_ text: String) { description = text }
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
        descriptor.uncapturedErrorCallbackInfo.callback = { _, _, message, _, _ in logGPU("error: \(string(message))") }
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
        #if os(Android)
        // With both, wgpu opens a window for Vulkan and for OpenGL ES. Android's Vulkan then keeps it
        // to itself, also on a device where Vulkan has nothing to draw with, and OpenGL ES fails.
        if let vulkan = instance(for: WGPUInstanceBackend_Vulkan) {
            if wgpuInstanceEnumerateAdapters(vulkan, nil, nil) > 0 { return vulkan }
            wgpuInstanceRelease(vulkan)
        }
        let instance = instance(for: WGPUInstanceBackend_GL)
        #else
        let instance = wgpuCreateInstance(nil)
        #endif
        guard let instance else { throw GPUError("WebGPU doesn't start") }
        return instance
    }

    #if os(Android)
    private static func instance(for backend: WGPUInstanceBackend) -> WGPUInstance? {
        var extras = WGPUInstanceExtras()
        extras.chain.sType = WGPUSType(rawValue: WGPUSType_InstanceExtras.rawValue)
        extras.backends = backend
        return withUnsafeMutablePointer(to: &extras) { pointer in
            pointer.withMemoryRebound(to: WGPUChainedStruct.self, capacity: 1) { chain in
                var descriptor = WGPUInstanceDescriptor()
                descriptor.nextInChain = chain
                return wgpuCreateInstance(&descriptor)
            }
        }
    }
    #endif

    /// For shaders in WGSL. Release it with `wgpuShaderModuleRelease`.
    public func makeShader(_ code: String) throws -> WGPUShaderModule {
        // A mistake in the code is reported to the error scope, not by the call.
        wgpuDevicePushErrorScope(device, WGPUErrorFilter_Validation)
        let module: WGPUShaderModule? = withView(code) { code in
            var source = WGPUShaderSourceWGSL()
            source.chain.sType = WGPUSType_ShaderSourceWGSL
            source.code = code
            return withUnsafeMutablePointer(to: &source) { pointer in
                pointer.withMemoryRebound(to: WGPUChainedStruct.self, capacity: 1) { chain in
                    var descriptor = WGPUShaderModuleDescriptor()
                    descriptor.nextInChain = chain
                    return wgpuDeviceCreateShaderModule(device, &descriptor)
                }
            }
        }
        if let message = popError() {
            if let module { wgpuShaderModuleRelease(module) }
            throw GPUError(message)
        }
        guard let module else { throw GPUError("the shader doesn't compile") }
        return module
    }

    /// Draws triangles with two functions of a shader. Release it with `wgpuRenderPipelineRelease`.
    public func makePipeline(_ shader: WGPUShaderModule, vertex: String, fragment: String, format: WGPUTextureFormat) throws -> WGPURenderPipeline {
        var target = WGPUColorTargetState()
        target.format = format
        target.writeMask = WGPUColorWriteMask_All
        wgpuDevicePushErrorScope(device, WGPUErrorFilter_Validation)
        let pipeline: WGPURenderPipeline? = withView(vertex) { vertexName in withView(fragment) { fragmentName in
            withUnsafePointer(to: &target) { target in
                var stage = WGPUFragmentState()
                stage.module = shader
                stage.entryPoint = fragmentName
                stage.targetCount = 1
                stage.targets = target
                return withUnsafePointer(to: &stage) { stage in
                    var descriptor = WGPURenderPipelineDescriptor()
                    descriptor.vertex.module = shader
                    descriptor.vertex.entryPoint = vertexName
                    descriptor.primitive.topology = WGPUPrimitiveTopology_TriangleList
                    descriptor.multisample.count = 1
                    descriptor.multisample.mask = .max
                    descriptor.fragment = stage
                    return wgpuDeviceCreateRenderPipeline(device, &descriptor)
                }
            }
        } }
        if let message = popError() {
            if let pipeline { wgpuRenderPipelineRelease(pipeline) }
            throw GPUError(message)
        }
        guard let pipeline else { throw GPUError("no pipeline") }
        return pipeline
    }

    /// Release it with `wgpuBufferRelease`.
    public func makeBuffer(size: Int, usage: WGPUBufferUsage) -> WGPUBuffer {
        var descriptor = WGPUBufferDescriptor()
        descriptor.usage = usage | WGPUBufferUsage_CopyDst
        descriptor.size = UInt64((size + 15) / 16 * 16)
        return wgpuDeviceCreateBuffer(device, &descriptor)
    }

    /// Gives a shader its uniform and storage buffers: `@group(0) @binding(0)`, `@binding(1)` and so on.
    /// Release it with `wgpuBindGroupRelease`.
    public func makeGroup(_ pipeline: WGPURenderPipeline, buffers: [WGPUBuffer]) -> WGPUBindGroup {
        let entries = buffers.enumerated().map { index, buffer in
            var entry = WGPUBindGroupEntry()
            entry.binding = UInt32(index)
            entry.buffer = buffer
            entry.size = wgpuBufferGetSize(buffer)
            return entry
        }
        let layout = wgpuRenderPipelineGetBindGroupLayout(pipeline, 0)
        defer { wgpuBindGroupLayoutRelease(layout) }
        return entries.withUnsafeBufferPointer { entries in
            var descriptor = WGPUBindGroupDescriptor()
            descriptor.layout = layout
            descriptor.entryCount = entries.count
            descriptor.entries = entries.baseAddress
            return wgpuDeviceCreateBindGroup(device, &descriptor)
        }
    }

    /// Fills a buffer from its start. `values` are numbers, or structs of them laid out as the shader expects.
    public func write<T: BitwiseCopyable>(_ values: [T], to buffer: WGPUBuffer) {
        values.withUnsafeBytes { wgpuQueueWriteBuffer(queue, buffer, 0, $0.baseAddress, $0.count) }
    }

    func submit(_ commands: WGPUCommandBuffer?) {
        guard var commands else { return }
        withUnsafePointer(to: &commands) { $0.withMemoryRebound(to: WGPUCommandBuffer?.self, capacity: 1) { wgpuQueueSubmit(queue, 1, $0) } }
        wgpuCommandBufferRelease(commands)
    }

    private func popError() -> String? {
        let found = Answer<String>()
        var call = WGPUPopErrorScopeCallbackInfo()
        call.mode = WGPUCallbackMode_AllowProcessEvents
        call.userdata1 = Unmanaged.passUnretained(found).toOpaque()
        call.callback = { _, type, message, data, _ in
            guard type != WGPUErrorType_NoError else { return }
            Unmanaged<Answer<String>>.fromOpaque(data!).takeUnretainedValue().value = string(message)
        }
        _ = wgpuDevicePopErrorScope(device, call)
        wgpuInstanceProcessEvents(instance)
        return found.value
    }

    deinit {
        wgpuQueueRelease(queue)
        wgpuDeviceRelease(device)
        wgpuAdapterRelease(adapter)
        wgpuInstanceRelease(instance)
    }
}
