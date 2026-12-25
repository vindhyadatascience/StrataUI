import SwiftUI

/// What a canvas does to a part of its picture as a whole. Each is 100 points wide, on white.
struct CanvasLayersScreen: View {
    private let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
    private let half = Path(CGRect(x: 0, y: 0, width: 50, height: 100)), box = Path(CGRect(x: 30, y: 30, width: 40, height: 40))
    private let all = Path(CGRect(x: 0, y: 0, width: 100, height: 100))

    private func canvas(_ name: String, _ draw: @escaping (inout GraphicsContext) -> Void) -> some View {
        Canvas { context, _ in draw(&context) }.frame(width: 100, height: 100).background(Color(red: 1, green: 1, blue: 1)).named(name)
    }

    private func styled(_ name: String, _ style: some ShapeStyle) -> some View {
        ZStack {
            Color(red: 1, green: 1, blue: 1)
            Rectangle().fill(style).frame(width: 40, height: 40)
        }
        .frame(width: 100, height: 100).named(name)
    }

    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: "canvas layers")
            HStack(spacing: 8) {
                canvas("blur") { $0.addFilter(.blur(radius: 10)); $0.fill(half, with: .color(blue)) }
                canvas("shadow") { $0.addFilter(.shadow(color: red, radius: 0, x: 10, y: 10)); $0.fill(box, with: .color(blue)) }
                canvas("threshold") {
                    $0.addFilter(.alphaThreshold(min: 0.5, color: red))
                    $0.addFilter(.blur(radius: 10))
                    $0.fill(half, with: .color(blue))
                }
            }
            HStack(spacing: 8) {
                canvas("contrast") {
                    $0.addFilter(.contrast(3))
                    $0.addFilter(.brightness(0.3))
                    $0.fill(box, with: .color(Color(red: 0.2, green: 0.4, blue: 0.6)))
                }
                canvas("multiply") {
                    $0.fill(half, with: .color(Color(red: 1, green: 1, blue: 0)))
                    $0.blendMode = .multiply
                    $0.fill(box, with: .color(Color(red: 0.5, green: 0.5, blue: 1)))
                }
                canvas("layer") {
                    $0.opacity = 0.5
                    $0.drawLayer { layer in
                        layer.fill(half, with: .color(blue))
                        layer.fill(box, with: .color(red))
                    }
                }
            }
            HStack(spacing: 8) {
                canvas("mask") {
                    $0.clipToLayer(opacity: 0.5) { $0.fill(box, with: .color(red)) }
                    $0.fill(half, with: .color(blue))
                }
                canvas("inverse") { $0.clip(to: Path(ellipseIn: CGRect(x: 30, y: 30, width: 40, height: 40)), options: .inverse); $0.fill(all, with: .color(blue)) }
                canvas("turned") {
                    $0.translateBy(x: 50, y: 50)
                    $0.rotate(by: .degrees(90))
                    $0.addFilter(.shadow(color: red, radius: 0, x: 20, y: 0))
                    $0.fill(Path(CGRect(x: -10, y: -10, width: 20, height: 20)), with: .color(blue))
                }
            }
            HStack(spacing: 8) {
                Circle().subtracting(Circle().scale(0.5)).fill(blue).frame(width: 100, height: 100).background(Color(red: 1, green: 1, blue: 1)).named("ring")
                Rectangle().fill(blue.secondary).frame(width: 100, height: 100).background(Color(red: 1, green: 1, blue: 1)).named("secondary")
                Rectangle().fill(Color(red: 0, green: 0, blue: 0).gradient).frame(width: 100, height: 100).named("gradient")
            }
            HStack(spacing: 8) {
                styled("drop", blue.shadow(.drop(color: red, radius: 0, x: 10, y: 10)))
                styled("clear drop", blue.opacity(0.5).shadow(.drop(color: red, radius: 0, x: 10, y: 10)))
                styled("inner", blue.shadow(.inner(color: red, radius: 0, x: 10, y: 10)))
            }
        }
    }
}
