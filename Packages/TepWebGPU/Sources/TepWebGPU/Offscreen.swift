import CWebGPU
import Foundation

/// Draws into memory, for hosts that can't show a graphics surface among their views.
public final class OffscreenTarget {
    public static let format = WGPUTextureFormat_RGBA8Unorm
    public let width: Int, height: Int
    /// WebGPU wants rows of a multiple of 256 bytes.
    public let bytesPerRow: Int
    private let gpu: GPUDevice
    private let texture: WGPUTexture
    private let view: WGPUTextureView
    private let buffer: WGPUBuffer

    public init(gpu: GPUDevice, width: Int, height: Int) {
        (self.gpu, self.width, self.height) = (gpu, width, height)
        bytesPerRow = (width * 4 + 255) / 256 * 256
        var descriptor = WGPUTextureDescriptor()
        descriptor.usage = WGPUTextureUsage_RenderAttachment | WGPUTextureUsage_CopySrc
        descriptor.dimension = WGPUTextureDimension_2D
        descriptor.size = WGPUExtent3D(width: UInt32(width), height: UInt32(height), depthOrArrayLayers: 1)
        descriptor.format = Self.format
        descriptor.mipLevelCount = 1
        descriptor.sampleCount = 1
        texture = wgpuDeviceCreateTexture(gpu.device, &descriptor)
        view = wgpuTextureCreateView(texture, nil)
        var memory = WGPUBufferDescriptor()
        memory.usage = WGPUBufferUsage_MapRead | WGPUBufferUsage_CopyDst
        memory.size = UInt64(bytesPerRow * height)
        buffer = wgpuDeviceCreateBuffer(gpu.device, &memory)
    }

    /// Draws a frame and passes its pixels, which are gone afterwards. They are red, green, blue and
    /// opacity, in rows of `bytesPerRow`.
    public func frame<R>(_ draw: (GPUFrame) -> Void, time: Double = 0, _ body: (UnsafeRawBufferPointer) -> R) -> R? {
        frame(GPUFrame(gpu: gpu, view: view, width: width, height: height, time: time, elapsed: 0), draw, body)
    }

    func frame<R>(of content: GPUContent, _ draw: GPUContent.Draw, _ body: (UnsafeRawBufferPointer) -> R) -> R? {
        frame(content.frame(on: gpu, view: view, width: width, height: height), draw, body)
    }

    private func frame<R>(_ frame: GPUFrame, _ draw: (GPUFrame) -> Void, _ body: (UnsafeRawBufferPointer) -> R) -> R? {
        draw(frame)
        let encoder = wgpuDeviceCreateCommandEncoder(gpu.device, nil)
        var from = WGPUTexelCopyTextureInfo()
        from.texture = texture
        from.aspect = WGPUTextureAspect_All
        var to = WGPUTexelCopyBufferInfo()
        to.buffer = buffer
        to.layout.bytesPerRow = UInt32(bytesPerRow)
        to.layout.rowsPerImage = UInt32(height)
        var size = WGPUExtent3D(width: UInt32(width), height: UInt32(height), depthOrArrayLayers: 1)
        wgpuCommandEncoderCopyTextureToBuffer(encoder, &from, &to, &size)
        gpu.submit(wgpuCommandEncoderFinish(encoder, nil))
        wgpuCommandEncoderRelease(encoder)
        var call = WGPUBufferMapCallbackInfo()
        call.mode = WGPUCallbackMode_AllowProcessEvents
        call.callback = { _, _, _, _ in }
        _ = wgpuBufferMapAsync(buffer, WGPUMapMode_Read, 0, bytesPerRow * height, call)
        _ = wgpuDevicePoll(gpu.device, 1, nil)
        guard let pixels = wgpuBufferGetConstMappedRange(buffer, 0, bytesPerRow * height) else { return nil }
        defer { wgpuBufferUnmap(buffer) }
        return body(UnsafeRawBufferPointer(start: pixels, count: bytesPerRow * height))
    }

    deinit {
        wgpuBufferRelease(buffer)
        wgpuTextureViewRelease(view)
        wgpuTextureRelease(texture)
    }
}
