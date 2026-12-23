import TepWebGPU

/// A triangle that turns, in `Scene` radians a second.
final class TriangleRenderer: GPURenderer {
    typealias Scene = Double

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

    private let pipeline: WGPURenderPipeline
    private let uniforms: WGPUBuffer
    private let group: WGPUBindGroup
    private var angle = 0.0

    init(gpu: GPUDevice, format: WGPUTextureFormat) throws {
        let shader = try gpu.makeShader(Self.shader)
        defer { wgpuShaderModuleRelease(shader) }
        pipeline = try gpu.makePipeline(shader, vertex: "corner", fragment: "color", format: format)
        uniforms = gpu.makeBuffer(size: 8, usage: WGPUBufferUsage_Uniform)
        group = gpu.makeGroup(pipeline, buffers: [uniforms])
    }

    func draw(_ speed: Double, in frame: GPUFrame) {
        angle = (angle + frame.elapsed * speed).truncatingRemainder(dividingBy: 2 * .pi)
        frame.gpu.write([Float(angle), Float(frame.width) / Float(frame.height)], to: uniforms)
        frame.render { pass in
            wgpuRenderPassEncoderSetPipeline(pass, pipeline)
            wgpuRenderPassEncoderSetBindGroup(pass, 0, group, 0, nil)
            wgpuRenderPassEncoderDraw(pass, 3, 1, 0, 0)
        }
    }

    deinit {
        wgpuBindGroupRelease(group)
        wgpuBufferRelease(uniforms)
        wgpuRenderPipelineRelease(pipeline)
    }
}
