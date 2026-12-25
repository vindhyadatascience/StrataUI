import SwiftUI

@Observable
private final class MarkerModel { var isBlue = false }

private struct Marker: View {
    let model: MarkerModel
    var body: some View { (model.isBlue ? Color(red: 0, green: 0, blue: 1) : Color(red: 1, green: 0, blue: 0)).frame(width: 20, height: 10) }
}

/// Views as symbols of a canvas, which is 200 x 100 points, on white.
struct CanvasSymbolsScreen: View {
    @State private var model = MarkerModel()
    @State private var sizes = ""

    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: "canvas symbols")
            Canvas { context, _ in
                guard let marker = context.resolveSymbol(id: 1), let moved = context.resolveSymbol(id: 2) else { return }
                context.draw(marker, at: CGPoint(x: 100, y: 50))
                context.draw(moved, at: CGPoint(x: 40, y: 80))
                context.opacity = 0.5
                context.draw(marker, in: CGRect(x: 150, y: 0, width: 40, height: 40))
            } symbols: {
                Marker(model: model).tag(1)
                Color(red: 0, green: 1, blue: 0).frame(width: 10, height: 10).offset(x: 10).tag(2)
            }
            .frame(width: 200, height: 100).background(Color(red: 1, green: 1, blue: 1)).named("symbols")
            Canvas { context, _ in
                let found = [context.resolveSymbol(id: "marker"), context.resolveSymbol(id: "color"), context.resolveSymbol(id: "none")]
                let told = found.map { $0.map { "\(Int($0.size.width))x\(Int($0.size.height))" } ?? "nil" }.joined(separator: " ")
                Task { @MainActor in if sizes != told { sizes = told } }
            } symbols: {
                Marker(model: model).padding(5).tag("marker")
                Color.red.tag("color")
            }
            .frame(width: 60, height: 40)
            Text(verbatim: "sizes \(sizes)")
            Button("Blue") { model.isBlue = true }
        }
    }
}
