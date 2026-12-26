import SwiftUI

/// An image that is drawn, 40 x 20 points: red above, and nothing below. It draws beyond its size, which isn't seen.
struct DrawnImagesScreen: View {
    private let bar = Image(size: CGSize(width: 40, height: 20)) { context in
        context.fill(Path(CGRect(x: 0, y: 0, width: 60, height: 10)), with: .color(Color(red: 1, green: 0, blue: 0)))
    }
    private let white = Color(red: 1, green: 1, blue: 1)

    private static let data = TepRasterImageEncoder.encodePNG(
        rgba: Data((0..<800).flatMap { _ in [255, 0, 0, 255] as [UInt8] }), width: 40, height: 20
    )

    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: "drawn images")
            bar.frame(width: 80, height: 40).background(white).named("own")
            bar.resizable().frame(width: 80, height: 80).background(white).named("resized")
            bar.resizable().scaledToFit().frame(width: 80, height: 80).background(white).named("fitted")
            Canvas { context, _ in context.draw(bar, at: CGPoint(x: 40, y: 40)) }
                .frame(width: 80, height: 80).background(white).named("inCanvas")
            Text("\(bar)").background(white).named("inText")
            if let data = Self.data { Text("\(Image(data: data, scale: 1))").background(white).named("dataInText") }
        }
    }
}
