import SwiftUI

/// Shapes with corners that follow a container's.
struct ContainerShapesScreen: View {
    @State private var margin: CGFloat = 40

    private func box(_ name: String, @ViewBuilder _ inner: () -> some View) -> some View {
        inner().padding(margin).frame(width: 200, height: 200).background(.white)
            .containerShape(.rect(cornerRadius: 60))
            .accessibilityElement(children: .ignore).accessibilityLabel(name)
    }

    var body: some View {
        VStack(spacing: 10) {
            Button("Wider") { margin = 10 }
            Canvas { context, _ in
                let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
                let mesh = MeshGradient(width: 2, height: 2, points: [[0, 0], [100, 0], [0, 40], [100, 40]], colors: [red, red, blue, blue], background: Color(red: 0, green: 1, blue: 0))
                context.fill(Path(CGRect(x: 10, y: 0, width: 180, height: 40)), with: .meshGradient(mesh))
            }
            .frame(width: 200, height: 40).background(.white).accessibilityLabel("mesh")
            box("filled") { ConcentricRectangle().fill(.red) }
            box("clipped") { Color.red.clipShape(ConcentricRectangle()) }
            box("relative") { ContainerRelativeShape().fill(.red) }
        }
    }
}
