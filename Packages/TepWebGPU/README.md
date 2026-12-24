# TepWebGPU

`GPUView` shows what your own renderer draws with [WebGPU](https://www.w3.org/TR/webgpu/), among the other views. The
renderer is Swift and its shaders are WGSL, the same on every platform. [wgpu-native](https://github.com/gfx-rs/wgpu-native)
runs them with Metal, or with Vulkan. Use it for what a SwiftUI app would draw with `MTKView`. `Canvas` needs no package.

```swift
import SwiftUI
import TepWebGPU

GPUView(TriangleRenderer.self, scene: speed, isPaused: !turns) { error in problem = "\(error)" }
    .frame(width: 300, height: 300)
```

| Platform | How it shows | Tried on |
| --- | --- | --- |
| macOS | a thread draws on a `CAMetalLayer` | Apple silicon |
| iOS | the same | the simulator only |
| Android | a thread draws on a `SurfaceView` | a phone with Android 17 |
| Linux | drawn off screen and copied to a `GtkPicture` | a software driver only |
| Windows | | missing (`strata-7rca`) |

## Add it to an app

It is a package of its own, so that apps without it don't download wgpu-native. Use it from a checkout of TepUI, as SwiftPM
finds no package in a folder of a repository that it downloads:

```bash
TepUI/Packages/TepWebGPU/setup.sh     # downloads wgpu-native for this computer and for Android, with curl and unzip
```

```swift
.package(path: "../TepUI/Packages/TepWebGPU"),
// and in the target with your views:
.product(name: "TepWebGPU", package: "TepWebGPU"),
```

`setup.sh linux-x86_64 android-aarch64` gets only those. The app needs Swift 6.2 or later, and on Linux a driver for Vulkan,
such as the package `mesa-vulkan-drivers`. The library adds about 2.7 MB to the download of an Android app. An app that you
ship has to name the licenses in TepUI's [NOTICE](../../NOTICE).

## A renderer

[Triangle.swift](Demo/Sources/GPUDemoUI/Triangle.swift) is a whole one. A renderer conforms to `GPURenderer`:

- `Scene` is what the view tells it, a `Sendable` type of yours. The renderer gets the newest with every frame.
- `init(gpu:format:)` makes the pipelines and buffers. `GPUDevice` has short forms for the usual: `makeShader`, `makePipeline`,
  `makeBuffer`, `makeGroup` and `write`. A mistake in a shader is an error that says where it is.
- `draw(_:in:)` draws one `GPUFrame`, which knows its size in pixels and the time. `frame.render { pass in … }` covers one
  render pass. For more, use the functions of `webgpu.h` with `gpu.device` and `frame.view`. They come with `import TepWebGPU`.
- What a `wgpu…Create…` function or `make…` returns is yours to release, usually in `deinit`.

A renderer lasts as long as its view, also while the app is in the background, when nothing is drawn. It isn't called on the
main actor. While `isPaused`, time stands still and only a new scene or size is drawn.

`OffscreenTarget` draws without a view and gives the pixels, such as for tests or a picture to save.

On Android, a `GPUView` can't have round corners or be transparent, as it is a window of its own under the app's.

## Coming from Metal

| Metal | Here |
| --- | --- |
| `MTKView`, its delegate's `draw(in:)` | `GPUView`, `draw(_:in:)` |
| `MTLDevice`, `MTLCommandQueue` | `gpu.device`, `gpu.queue` |
| a `.metal` file | WGSL in a string: `float4` is `vec4f`, `[[buffer(0)]]` is `@group(0) @binding(0)` |
| `MTLRenderCommandEncoder` | `WGPURenderPassEncoder` |
| `setVertexBytes` | a uniform buffer and `gpu.write` |

## The demo and the tests

```bash
swift test                            # colors, errors, pausing, and on a Mac a real window
cd Demo && swift run GPUDemo
Tests/build-demo.sh arm64 && Tests/demo_test.py Demo/dist/*.apk     # with an Android phone connected
```
