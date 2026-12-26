import Foundation
import Testing
@testable import TepCore

@Suite("Shape types and paints") @MainActor
struct ShapeTypesTests {
    private let frame = CGRect(x: 0, y: 0, width: 100, height: 60)

    @Test("Shapes made from others have the outline that Apple's have")
    func outlines() {
        func box(_ shape: some Shape) -> CGRect { shape.path(in: frame).boundingRect }
        #expect(box(Rectangle().inset(by: 10)) == CGRect(x: 10, y: 10, width: 80, height: 40))
        #expect(box(Rectangle().inset(by: 10).inset(by: 5)) == CGRect(x: 15, y: 15, width: 70, height: 30))
        #expect(box(Circle().inset(by: 10)) == CGRect(x: 30, y: 10, width: 40, height: 40))
        #expect(box(Rectangle().inset(by: 40)).height == 0, "too much of an inset leaves nothing")
        #expect(box(Rectangle().offset(x: 20, y: 5)) == CGRect(x: 20, y: 5, width: 100, height: 60))
        #expect(box(Rectangle().scale(0.5)) == CGRect(x: 25, y: 15, width: 50, height: 30))
        #expect(box(Rectangle().size(width: 30, height: 20)) == CGRect(x: 0, y: 0, width: 30, height: 20))
        #expect(box(Rectangle().size(width: 30, height: 20, anchor: .center)) == CGRect(x: 35, y: 20, width: 30, height: 20))
        #expect(box(Rectangle().transform(CGAffineTransform(scaleX: 2, y: 1))).width == 200)
        #expect(box(AnyShape(Rectangle().offset(x: 7))).minX == 7)
        #expect(RoundedRectangle(cornerRadius: 20).inset(by: 6).inset(by: 4).shape.cornerRadius == 10)
    }

    @Test("AnyShape keeps the native box of a shape that has one")
    func anyShape() {
        #expect(AnyShape(Capsule()).shapeKind == "capsule" && AnyShape(RoundedRectangle(cornerRadius: 7)).shapeCornerRadius == 7)
        #expect(AnyShape(UnevenRoundedRectangle(topLeadingRadius: 9)).isDrawn(in: nil) && AnyShape(AnyShape(Path(frame))).isDrawn(in: nil))
    }

    @Test("Concentric corners are the container's, and others are what they say")
    func concentric() {
        var environment = EnvironmentValues()
        environment.containerShape = _ContainerShape(kind: "roundedRectangle", cornerRadius: 20)
        func isFilled(_ shape: ConcentricRectangle, _ x: CGFloat, _ y: CGFloat) -> Bool { shape.path(in: frame, environment: environment).contains(CGPoint(x: x, y: y)) }
        // The corner of a radius of 20 has nothing at (5, 5), and one of 10 has.
        #expect(!isFilled(ConcentricRectangle(), 5, 5) && isFilled(ConcentricRectangle(), 7, 7))
        #expect(isFilled(ConcentricRectangle().inset(by: 0), 50, 1))
        let bottom = ConcentricRectangle(uniformTopCorners: 0, uniformBottomCorners: .concentric)
        #expect(isFilled(bottom, 1, 1) && !isFilled(bottom, 5, 55))
        #expect(!isFilled(ConcentricRectangle(corners: .concentric(minimum: 30)), 8, 8))
        #expect(ConcentricRectangle().path(in: frame).contains(CGPoint(x: 1, y: 1)), "no container has no round corners")
    }

    @Test("A corner's radius is the container's less the distance to it, as on macOS")
    func concentricRadii() {
        let container = CGRect(x: 0, y: 0, width: 200, height: 100)
        func radii(_ shape: _ContainerShape, _ left: CGFloat, _ top: CGFloat, _ right: CGFloat, _ bottom: CGFloat) -> [CGFloat] {
            var environment = EnvironmentValues()
            environment.containerShape = shape
            environment.containerBounds = container
            let all = environment.concentricRadii(in: CGRect(x: left, y: top, width: 200 - left - right, height: 100 - top - bottom))
            return [all.topLeading, all.topTrailing, all.bottomLeading, all.bottomTrailing]
        }
        let round = _ContainerShape(kind: "roundedRectangle", cornerRadius: 30)
        #expect(radii(round, 0, 0, 0, 0) == [30, 30, 30, 30])
        #expect(radii(round, 10, 4, 10, 4) == [20, 20, 20, 20])
        #expect(radii(round, 28, 5, 0, 0) == [2, 25, 2, 30])
        #expect(radii(round, 40, 40, 40, 40) == [0, 0, 0, 0])
        #expect(radii(_ContainerShape(kind: "capsule", cornerRadius: 9999), 10, 10, 10, 10) == [40, 40, 40, 40])
        let uneven = RectangleCornerRadii(topLeading: 40, bottomLeading: 0, bottomTrailing: 20, topTrailing: 0)
        #expect(radii(_ContainerShape(kind: "custom", radii: uneven), 10, 10, 10, 10) == [30, 0, 0, 10])
    }

    @Test("A shape in AnyShape animates, and one of another kind doesn't")
    func anyShapeAnimates() {
        var from = AnyShape(RoundedRectangle(cornerRadius: 0).trim(from: 0, to: 0.2))
        let to = AnyShape(RoundedRectangle(cornerRadius: 0).trim(from: 0, to: 0.6))
        var step = to.animatableData - from.animatableData
        step.scale(by: 0.5)
        from.animatableData += step
        #expect(abs((from.base as? _TrimmedShape<RoundedRectangle>)?.end ?? 0) - 0.4 < 0.001)
        #expect(from.animatableData + .zero == from.animatableData && .zero - step + step == _AnyAnimatableData(value: step.value.map { var zero = $0; zero.scale(by: 0); return zero }))
        let circle = AnyShape(Circle()).animatableData
        #expect((from.animatableData + circle) == from.animatableData)
    }

    @Test("A gradient as the foreground reaches texts, symbols and bare shapes, until another style")
    func foregroundGradients() throws {
        struct Line: Shape { func path(in rect: CGRect) -> Path { Path(CGRect(x: 0, y: 0, width: rect.width, height: 2)) } }
        let fade = LinearGradient(colors: [.red, .blue], startPoint: .leading, endPoint: .trailing)
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            VStack {
                Text("inherits")
                Text("green").foregroundStyle(.green)
                Text("sweeps").foregroundStyle(AngularGradient(colors: [.red, .blue], center: .center))
                Label("label", systemImage: "star")
                Circle()
                Line()
                Path(CGRect(x: 0, y: 0, width: 9, height: 9))
            }
            .foregroundStyle(fade)
            Text("own").foregroundStyle(fade)
            Text("tinted").foregroundStyle(LinearGradient(colors: [.clear, .blue], startPoint: .top, endPoint: .bottom).opacity(0.5))
            Text("plain")
        })
        defer { reconciler.unmount() }
        func paint(_ text: String) -> ForegroundPaint? {
            backend.findWidgets { $0.descriptor.properties.text == text }.first?.descriptor.properties.foregroundPaint
        }
        let linear = try #require(paint("inherits"))
        #expect(linear.paint.kind == .linear && linear.paint.stops.map(\.color) == [.red, .blue])
        #expect(linear.placed(in: CGSize(width: 80, height: 20)).end == LayoutPoint(x: 80, y: 10))
        #expect(paint("own") == linear && paint("label") == linear)
        #expect(paint("green") == nil && paint("plain") == nil && paint("sweeps")?.paint.kind == .angular)
        #expect(backend.findWidgets { $0.descriptor.kind == .image }.first?.descriptor.properties.foregroundPaint == linear)
        // A host cuts the gradient out with the text, whose color must not be clear then.
        #expect(backend.findWidgets { $0.descriptor.properties.text == "tinted" }.first?.descriptor.properties.foregroundColor?.opacity == 1)
        let circle = try #require(backend.findWidgets { $0.descriptor.properties.shapeKind == "circle" }.first?.descriptor.properties)
        #expect(circle.gradientStops?.count == 2 && circle.gradientEnd == .trailing && circle.foregroundPaint == nil)
        let drawn = backend.findWidgets { $0.descriptor.properties.canvasCommands?.isEmpty == false }.compactMap(\.descriptor.properties.canvasCommands)
        #expect(drawn.count == 2 && drawn.allSatisfy { if case .fillLinearGradient = $0[0] { true } else { false } })
    }

    @Test("A mesh's colors are where its points are, on the curves between them")
    func meshes() throws {
        func mesh(_ points: [SIMD2<Double>], _ columns: Int, isSmooth: Bool = true) throws -> CanvasMesh {
            try #require(CanvasMesh(
                columns: columns, rows: points.count / columns, places: CanvasMesh.places(through: points, columns: columns, rows: points.count / columns),
                colors: points.map { _ in .red }, isSmooth: isSmooth, in: CGSize(width: 100, height: 100)
            ))
        }
        let bent = try mesh([[0, 0], [0.5, 0.4], [1, 0], [0, 1], [0.5, 1], [1, 1]], 3)
        #expect(bent.cornersInRow == 17 && bent.cornersInColumn == 9 && bent.corners.count == 17 * 9 * 2)
        #expect(bent.corners[16] == 50 && bent.corners[17] == 40 && Array(bent.corners.suffix(2)) == [100, 100])
        // SwiftUI on macOS 27 has the edge at these heights, for every tenth of the width up to the middle.
        for (x, y) in [(10.0, 9.9), (20, 21.4), (30, 31.6), (40, 37.9)] {
            let edge = (0..<17).map { (bent.corners[2 * $0], bent.corners[2 * $0 + 1]) }
            let after = try #require(edge.firstIndex { $0.0 >= x }), (a, b) = (edge[after - 1], edge[after])
            let height = a.1 + (b.1 - a.1) * (x - a.0) / (b.0 - a.0)
            #expect(abs(height - y) < 0.6, "\(x): \(height)")
        }
        #expect((0...8).map { bent.mix(at: $0).part }[2] == 0.15625 && bent.mix(at: 8) == (1, 0) && bent.mix(at: 16) == (2, 0))
        #expect(try mesh([[0, 0], [1, 0], [0, 1], [1, 1]], 2, isSmooth: false).mix(at: 2).part == 0.25)

        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        let gradient = MeshGradient(width: 2, height: 2, points: [[0, 0], [1, 0], [0, 1], [1, 1]], colors: [.red, .blue, .red, .blue])
        reconciler.mount(VStack { Circle().fill(gradient); Rectangle().fill(AnyShapeStyle(gradient)).frame(width: 20, height: 20) })
        defer { reconciler.unmount() }
        #expect(backend.findWidgets { $0.descriptor.kind == .canvas }.count == 2, "a shape can be filled with one")
    }

    @Test("Caps, tiles and image paints say how an image fills its size")
    func resizing() {
        let image = Image(decorativeRGBA: Data(repeating: 255, count: 16), width: 2, height: 2)
        func found(_ view: some View) -> (ImageResizing?, String?) {
            let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
            reconciler.mount(view)
            defer { reconciler.unmount() }
            let properties = backend.findWidgets { $0.descriptor.kind == .image }.first?.descriptor.properties
            return (properties?.imageResizing, properties?.imageContentMode)
        }
        #expect(found(image.resizable()).0 == nil)
        #expect(found(image.resizable(resizingMode: .tile).interpolation(.none).aspectRatio(contentMode: .fit)) == (ImageResizing(isTiled: true), "fit"))
        let caps = EdgeInsets(top: 1, leading: 2, bottom: 3, trailing: 4)
        #expect(found(image.resizable(capInsets: caps)).0 == ImageResizing(top: 1, leading: 2, bottom: 3, trailing: 4))
        let paint = ImageResizing(isTiled: true, x: 0.5, width: 0.5, scale: 2)
        let part = CGRect(x: 0.5, y: 0, width: 0.5, height: 1)
        #expect(found(Circle().fill(ImagePaint(image: image, sourceRect: part, scale: 2))).0 == paint)
        #expect(found(Circle().fill(.image(image, sourceRect: part, scale: 2))).0 == paint)
    }

    @Test("A partial sweep fills the rest with its last and first colors, half each")
    func angularStops() {
        let red = ColorValue(semantic: .custom, red: 1, green: 0, blue: 0), blue = ColorValue(semantic: .custom, red: 0, green: 0, blue: 1)
        let stops = [GradientStop(color: red, location: 0), GradientStop(color: blue, location: 1)]
        func color(_ degrees: Double, from start: Double, to end: Double) -> ColorValue {
            let paint = CanvasPaint.angular(stops, center: LayoutPoint(x: 0, y: 0), from: .degrees(start), to: .degrees(end))
            let around = (degrees - paint.angle * 180 / .pi) / 360
            return paint.color(at: around - around.rounded(.down))
        }
        #expect(color(200, from: 0, to: 180) == blue && color(250, from: 0, to: 180) == blue && color(290, from: 0, to: 180) == red)
        #expect(color(270, from: 90, to: 180) == blue && color(350, from: 90, to: 180) == red)
        #expect(abs(color(90, from: 180, to: 0).red - 0.5) < 0.01 && color(170, from: 180, to: 0).red > 0.9, "backwards")
        #expect(color(90, from: 0, to: 0) == blue && color(200, from: 0, to: 0) == red)
    }

    @Test("Any gradient fills and outlines a shape, also through AnyShapeStyle")
    func paints() {
        func commands(_ view: some View) -> [CanvasDrawCommand] {
            let backend = MockBackend(autoFlush: true)
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(view.frame(width: 100, height: 60))
            for widget in backend.findWidgets(where: { $0.descriptor.properties.gestureKind == "geometry" }) {
                backend.layOut(widget.handle, size: CGSize(width: 100, height: 60))
            }
            reconciler.flushIfNeeded()
            return backend.findFirst(kind: .canvas)?.descriptor.properties.canvasCommands ?? []
        }
        func paint(_ view: some View) -> (CanvasPaint.Kind, Bool)? {
            for case .paint(_, let paint, let stroke, _) in commands(view) { return (paint.kind, stroke != nil) }
            return nil
        }
        let colors = [TepCore.Color.red, .blue]
        let across = LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
        #expect(paint(Circle().stroke(across, lineWidth: 4))! == (.linear, true))
        #expect(paint(Circle().trim(from: 0, to: 0.5).stroke(AngularGradient(colors: colors, center: .center), lineWidth: 4))! == (.angular, true))
        #expect(paint(Circle().fill(AngularGradient(colors: colors, center: .center)))! == (.angular, false))
        #expect(paint(Capsule().fill(AnyShapeStyle(EllipticalGradient(colors: colors))))! == (.radial, false))
        #expect(paint(EllipticalGradient(colors: colors))! == (.radial, false))
        #expect(paint(Rectangle().fill(style: FillStyle(eoFill: true)))! == (.color, false))
        #expect(commands(Rectangle().offset(x: 20).fill(across)).first == .translate(x: 0, y: 0), "its canvas is as large as its outline")
    }
}
