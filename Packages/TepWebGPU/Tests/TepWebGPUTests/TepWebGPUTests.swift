import Foundation
import Testing
@testable import TepWebGPU
#if os(macOS)
import AppKit
import SwiftUI
#endif

/// Fills the left half with the scene's color.
private final class HalfRenderer: GPURenderer {
    typealias Scene = [Float]

    private let pipeline: WGPURenderPipeline, color: WGPUBuffer, group: WGPUBindGroup

    init(gpu: GPUDevice, format: WGPUTextureFormat) throws {
        let shader = try gpu.makeShader("""
        @group(0) @binding(0) var<uniform> color: vec4f;
        @vertex fn corner(@builtin(vertex_index) index: u32) -> @builtin(position) vec4f {
            var corners = array(vec2f(-1, -1), vec2f(0, -1), vec2f(-1, 1), vec2f(-1, 1), vec2f(0, -1), vec2f(0, 1));
            return vec4f(corners[index], 0, 1);
        }
        @fragment fn fill() -> @location(0) vec4f { return color; }
        """)
        defer { wgpuShaderModuleRelease(shader) }
        pipeline = try gpu.makePipeline(shader, vertex: "corner", fragment: "fill", format: format)
        color = gpu.makeBuffer(size: 16, usage: WGPUBufferUsage_Uniform)
        group = gpu.makeGroup(pipeline, buffers: [color])
    }

    func draw(_ scene: [Float], in frame: GPUFrame) {
        frame.gpu.write(scene, to: color)
        frame.render(clear: WGPUColor(r: 0, g: 0, b: 1, a: 1)) { pass in
            wgpuRenderPassEncoderSetPipeline(pass, pipeline)
            wgpuRenderPassEncoderSetBindGroup(pass, 0, group, 0, nil)
            wgpuRenderPassEncoderDraw(pass, 6, 1, 0, 0)
        }
    }

    deinit {
        wgpuBindGroupRelease(group)
        wgpuBufferRelease(color)
        wgpuRenderPipelineRelease(pipeline)
    }
}

private struct BrokenRenderer: GPURenderer {
    init(gpu: GPUDevice, format: WGPUTextureFormat) throws { _ = try gpu.makeShader("this is no shader") }
    func draw(_ scene: Void, in frame: GPUFrame) {}
}

@Suite("WebGPU", .serialized)
struct TepWebGPUTests {
    @Test("A frame has the colors that the shader gives it, in every size")
    func pixels() throws {
        let gpu = try GPUDevice()
        let content = GPUContent(HalfRenderer.self, scene: [1, 0, 0, 1], onFailure: nil)
        let draw = try content.renderer(on: gpu, format: OffscreenTarget.format)
        for (width, height) in [(100, 50), (64, 64), (333, 7)] {
            let target = OffscreenTarget(gpu: gpu, width: width, height: height)
            func color(_ x: Int, _ y: Int) -> [UInt8]? {
                target.frame(of: content, draw) { pixels in (0..<4).map { pixels[y * target.bytesPerRow + x * 4 + $0] } }
            }
            #expect(color(2, height - 1) == [255, 0, 0, 255])
            #expect(color(width - 2, 0) == [0, 0, 255, 255])
            content.update(scene: [0, 1, 0, 1] as [Float], isPaused: false)
            #expect(color(2, 0) == [0, 255, 0, 255], "a new scene")
            content.update(scene: [1, 0, 0, 1] as [Float], isPaused: false)
        }
    }

    @Test("A mistake in a shader is an error that says what is wrong")
    func shaderMistake() throws {
        let gpu = try GPUDevice()
        let error = #expect(throws: GPUError.self) { _ = try BrokenRenderer(gpu: gpu, format: OffscreenTarget.format) }
        #expect(error?.description.isEmpty == false)
        #expect(throws: Never.self) { _ = try HalfRenderer(gpu: gpu, format: OffscreenTarget.format) }
    }

    @Test("While paused, time stands still and only what is new is drawn")
    func pausing() throws {
        let gpu = try GPUDevice()
        let content = GPUContent(HalfRenderer.self, scene: [1, 0, 0, 1], onFailure: nil)
        var texture = WGPUTextureDescriptor()
        texture.usage = WGPUTextureUsage_RenderAttachment
        texture.dimension = WGPUTextureDimension_2D
        texture.size = WGPUExtent3D(width: 1, height: 1, depthOrArrayLayers: 1)
        texture.format = OffscreenTarget.format
        texture.mipLevelCount = 1
        texture.sampleCount = 1
        let view = try #require(wgpuTextureCreateView(wgpuDeviceCreateTexture(gpu.device, &texture), nil))
        func time() -> Double { content.frame(on: gpu, view: view, width: 1, height: 1).time }
        #expect(time() == 0)
        Thread.sleep(forTimeInterval: 0.05)
        let moved = time()
        #expect(moved >= 0.05)
        #expect(content.needsFrame(sizeChanged: false) && content.needsFrame(sizeChanged: false))
        content.update(scene: [0, 1, 0, 1] as [Float], isPaused: true)
        #expect(content.needsFrame(sizeChanged: false), "the new scene")
        #expect(!content.needsFrame(sizeChanged: false) && content.needsFrame(sizeChanged: true))
        Thread.sleep(forTimeInterval: 0.05)
        #expect(time() == moved)
        content.update(scene: [0, 1, 0, 1] as [Float], isPaused: false)
        #expect(time() == moved, "it goes on from where it was")
    }

    #if os(macOS)
    /// Counts its frames.
    private final class CountingRenderer: GPURenderer {
        static let count = Count()
        final class Count: @unchecked Sendable {
            private let lock = NSLock()
            private var frames = 0, last = (0, 0), alive = 0
            func add(_ size: (Int, Int)) { lock.withLock { frames += 1; last = size } }
            func live(_ change: Int) { lock.withLock { alive += change } }
            var now: (frames: Int, size: (Int, Int), alive: Int) { lock.withLock { (frames, last, alive) } }
        }

        init(gpu: GPUDevice, format: WGPUTextureFormat) throws { Self.count.live(1) }
        deinit { Self.count.live(-1) }
        func draw(_ scene: Int, in frame: GPUFrame) {
            Self.count.add((frame.width, frame.height))
            frame.render { _ in }
        }
    }

    @Test("In a window it draws at the size of its view, stops while paused, and ends with the view")
    @MainActor func window() throws {
        // Only the windows of an app are visible, and nothing is drawn in others.
        // Its events say that they are, so they are handled while waiting.
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.finishLaunching()
        let count = CountingRenderer.count
        let window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 200, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        struct Content: View {
            var isPaused = false, isShown = true
            var body: some View { if isShown { GPUView(CountingRenderer.self, scene: 0, isPaused: isPaused) } }
        }
        let host = NSHostingView(rootView: Content())
        window.contentView = host
        window.level = .floating
        window.orderFrontRegardless()
        func wait(seconds: Double = 5, _ what: () -> Bool = { false }) -> Bool {
            let end = Date(timeIntervalSinceNow: seconds)
            while !what(), Date() < end {
                autoreleasepool {
                    if let event = NSApp.nextEvent(matching: .any, until: Date(timeIntervalSinceNow: 0.02), inMode: .default, dequeue: true) { NSApp.sendEvent(event) }
                }
            }
            return what()
        }
        let scale = Int(window.backingScaleFactor)
        #expect(wait { count.now.frames > 10 }, "\(count.now)")
        #expect(count.now.size == (200 * scale, 100 * scale))
        window.setContentSize(NSSize(width: 300, height: 150))
        #expect(wait { count.now.size == (300 * scale, 150 * scale) }, "\(count.now)")
        host.rootView = Content(isPaused: true)
        _ = wait(seconds: 0.2)
        let still = count.now.frames
        _ = wait(seconds: 0.2)
        #expect(count.now.frames == still)
        host.rootView = Content()
        #expect(wait { count.now.frames > still + 10 }, "\(count.now)")
        // Behind another window nobody sees it.
        let cover = NSWindow(contentRect: window.frame.insetBy(dx: -50, dy: -50), styleMask: [.borderless], backing: .buffered, defer: false)
        cover.isReleasedWhenClosed = false
        cover.level = .popUpMenu
        cover.orderFrontRegardless()
        #expect(wait { !window.occlusionState.contains(.visible) })
        _ = wait(seconds: 0.2)
        let covered = count.now.frames
        _ = wait(seconds: 0.2)
        #expect(count.now.frames == covered)
        cover.close()
        #expect(wait { count.now.frames > covered + 10 }, "\(count.now)")
        // The renderer stays while the view is out of its window, and ends with it.
        window.contentView = nil
        _ = wait(seconds: 0.2)
        let away = count.now.frames
        #expect(count.now.alive == 1)
        window.contentView = host
        #expect(wait { count.now.frames > away + 10 } && count.now.alive == 1, "\(count.now)")
        host.rootView = Content(isShown: false)
        #expect(wait { count.now.alive == 0 }, "\(count.now)")
        window.close()
    }
    #endif
}
