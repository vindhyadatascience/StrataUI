# WebGPU in a view (prototype)

`GPUView` shows what a Swift renderer draws with [WebGPU](https://www.w3.org/TR/webgpu/), among TepUI's other views. The
renderer and its shader (in WGSL) are the same everywhere. [wgpu-native](https://github.com/gfx-rs/wgpu-native) runs them with
Vulkan on Android and Linux, and with Metal on the Mac.

```swift
GPUView(speed: speed) { try TriangleRenderer(gpu: $0, format: $1) }
    .frame(width: 300, height: 300)
```

This is an experiment, not a product of TepUI: its names will change (`strata-7rca`).

| Platform | How it shows | State |
| --- | --- | --- |
| Android | a thread draws on a `SurfaceView` | works on a phone with Android 17; Android 9 isn't tried |
| Linux | drawn off screen and copied to a `GtkPicture` | works, tried with a software driver only |
| macOS | | only `gpucheck`, which draws in memory |
| Windows, iOS | | missing |

## Run it

`setup.sh` downloads the library for a platform, with `curl` and `unzip`. Its last line sets `WGPU_LIB`: run that line, too.

```bash
./setup.sh linux-x86_64               # or linux-aarch64, macos-aarch64, …
swift run gpucheck                    # checks the colors of a few pixels
cd Demo && swift run GPUDemo          # on Linux

./setup.sh android-aarch64
cd Demo && tepui package --target android --arch arm64
```

The library adds about 2.7 MB to the download of an Android app.
