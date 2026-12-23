import CWebGPU
import Foundation

/// Draws frames. Made for one format of pixels.
public protocol GPURenderer: AnyObject {
    init(gpu: GPUDevice, format: WGPUTextureFormat) throws
    func draw(into view: WGPUTextureView, width: Int, height: Int, time: Double)
}

public final class TriangleRenderer: GPURenderer {
    private static let shader = """
    struct Scene { angle: f32, aspect: f32 }
    @group(0) @binding(0) var<uniform> scene: Scene;
    struct Corner { @builtin(position) position: vec4f, @location(0) color: vec3f }

    @vertex fn corner(@builtin(vertex_index) index: u32) -> Corner {
        let angle = scene.angle + f32(index) * 2.0943951;
        var out: Corner;
        out.position = vec4f(-sin(angle) * 0.8 / scene.aspect, cos(angle) * 0.8, 0.0, 1.0);
        out.color = vec3f(f32(index == 0u), f32(index == 1u), f32(index == 2u));
        return out;
    }

    @fragment fn color(in: Corner) -> @location(0) vec4f { return vec4f(in.color, 1.0); }
    """

    private let gpu: GPUDevice
    private let pipeline: WGPURenderPipeline
    private let uniforms: WGPUBuffer
    private let group: WGPUBindGroup

    public init(gpu: GPUDevice, format: WGPUTextureFormat) throws {
        self.gpu = gpu
        let module: WGPUShaderModule? = withView(Self.shader) { code in
            var source = WGPUShaderSourceWGSL()
            source.chain.sType = WGPUSType_ShaderSourceWGSL
            source.code = code
            return withUnsafeMutablePointer(to: &source) { pointer in
                pointer.withMemoryRebound(to: WGPUChainedStruct.self, capacity: 1) { chain in
                    var descriptor = WGPUShaderModuleDescriptor()
                    descriptor.nextInChain = chain
                    return wgpuDeviceCreateShaderModule(gpu.device, &descriptor)
                }
            }
        }
        guard let module else { throw GPUError("the shader doesn't compile") }
        defer { wgpuShaderModuleRelease(module) }
        var target = WGPUColorTargetState()
        target.format = format
        target.writeMask = WGPUColorWriteMask_All
        let pipeline: WGPURenderPipeline? = withView("corner") { corner in withView("color") { color in
            withUnsafePointer(to: &target) { target in
                var fragment = WGPUFragmentState()
                fragment.module = module
                fragment.entryPoint = color
                fragment.targetCount = 1
                fragment.targets = target
                return withUnsafePointer(to: &fragment) { fragment in
                    var descriptor = WGPURenderPipelineDescriptor()
                    descriptor.vertex.module = module
                    descriptor.vertex.entryPoint = corner
                    descriptor.primitive.topology = WGPUPrimitiveTopology_TriangleList
                    descriptor.multisample.count = 1
                    descriptor.multisample.mask = .max
                    descriptor.fragment = fragment
                    return wgpuDeviceCreateRenderPipeline(gpu.device, &descriptor)
                }
            }
        } }
        guard let pipeline else { throw GPUError("no pipeline") }
        self.pipeline = pipeline
        var buffer = WGPUBufferDescriptor()
        buffer.usage = WGPUBufferUsage_Uniform | WGPUBufferUsage_CopyDst
        buffer.size = 16
        uniforms = wgpuDeviceCreateBuffer(gpu.device, &buffer)
        var entry = WGPUBindGroupEntry()
        entry.buffer = uniforms
        entry.size = 16
        let layout = wgpuRenderPipelineGetBindGroupLayout(pipeline, 0)
        defer { wgpuBindGroupLayoutRelease(layout) }
        group = withUnsafePointer(to: &entry) { entry in
            var descriptor = WGPUBindGroupDescriptor()
            descriptor.layout = layout
            descriptor.entryCount = 1
            descriptor.entries = entry
            return wgpuDeviceCreateBindGroup(gpu.device, &descriptor)
        }
    }

    public func draw(into view: WGPUTextureView, width: Int, height: Int, time: Double) {
        var scene: [Float] = [Float((time * 1.5).truncatingRemainder(dividingBy: 2 * .pi)), Float(width) / Float(max(height, 1)), 0, 0]
        wgpuQueueWriteBuffer(gpu.queue, uniforms, 0, &scene, 16)
        let encoder = wgpuDeviceCreateCommandEncoder(gpu.device, nil)
        var color = WGPURenderPassColorAttachment()
        color.view = view
        color.depthSlice = .max // WGPU_DEPTH_SLICE_UNDEFINED
        color.loadOp = WGPULoadOp_Clear
        color.storeOp = WGPUStoreOp_Store
        color.clearValue = WGPUColor(r: 0, g: 0, b: 0, a: 1)
        let pass = withUnsafePointer(to: &color) { color in
            var descriptor = WGPURenderPassDescriptor()
            descriptor.colorAttachmentCount = 1
            descriptor.colorAttachments = color
            return wgpuCommandEncoderBeginRenderPass(encoder, &descriptor)
        }
        wgpuRenderPassEncoderSetPipeline(pass, pipeline)
        wgpuRenderPassEncoderSetBindGroup(pass, 0, group, 0, nil)
        wgpuRenderPassEncoderDraw(pass, 3, 1, 0, 0)
        wgpuRenderPassEncoderEnd(pass)
        wgpuRenderPassEncoderRelease(pass)
        var commands = wgpuCommandEncoderFinish(encoder, nil)
        wgpuQueueSubmit(gpu.queue, 1, &commands)
        wgpuCommandBufferRelease(commands)
        wgpuCommandEncoderRelease(encoder)
    }

    deinit {
        wgpuBindGroupRelease(group)
        wgpuBufferRelease(uniforms)
        wgpuRenderPipelineRelease(pipeline)
    }
}
