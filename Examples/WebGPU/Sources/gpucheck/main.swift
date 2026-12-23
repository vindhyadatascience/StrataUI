import Foundation
import TepWebGPU

let gpu = try GPUDevice()
print("on", gpu.name)
let renderer = try TriangleRenderer(gpu: gpu, format: OffscreenTarget.format)
var failures = 0
@MainActor func check(_ name: String, _ ok: Bool, _ more: Any = "") { print(ok ? "ok   " : "FAIL ", name, ok ? "" : more); if !ok { failures += 1 } }
let target = OffscreenTarget(gpu: gpu, width: 300, height: 200)
/// At a part of the width and height, as RRGGBB.
@MainActor func color(_ x: Double, _ y: Double, time: Double) -> [Int] {
    target.frame(renderer, time: time) { pixels in
        let at = Int(y * 199) * target.bytesPerRow + Int(x * 299) * 4
        return (0..<3).map { Int(pixels[at + $0]) }
    } ?? []
}
let top = color(0.5, 0.12, time: 0), middle = color(0.5, 0.5, time: 0), corner = color(0.02, 0.02, time: 0)
check("the top corner is red", top[0] > 220 && top[1] < 40 && top[2] < 40, top)
check("the middle is a mix", middle.allSatisfy { (60...110).contains($0) }, middle)
check("nothing is outside", corner == [0, 0, 0], corner)
// 1.5 radians a second: half a turn later the red corner is at the bottom.
let turned = color(0.5, 0.88, time: .pi / 1.5)
check("it turns", turned[0] > 220 && turned[1] < 40, turned)
for (width, height) in [(400, 300), (1280, 800), (2560, 1440)] {
    let big = OffscreenTarget(gpu: gpu, width: width, height: height)
    _ = big.frame(renderer, time: 0) { _ in }
    var copy = [UInt8](repeating: 0, count: big.bytesPerRow * height)
    let start = DispatchTime.now().uptimeNanoseconds
    for i in 0..<60 { _ = big.frame(renderer, time: Double(i) / 60) { from in copy.withUnsafeMutableBytes { $0.copyMemory(from: from) } } }
    print(String(format: "%dx%d: %.2f ms a frame with the copy", width, height, Double(DispatchTime.now().uptimeNanoseconds - start) / 60e6))
}
exit(failures == 0 ? 0 : 1)
