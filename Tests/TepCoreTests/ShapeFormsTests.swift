import Foundation
import Testing
@testable import TepCore

/// What a path covers, on a grid of points.
private func area(_ path: Path, in size: Int = 40) -> Int {
    (0..<size).reduce(0) { sum, y in
        sum + (0..<size).count { x in path.contains(CGPoint(x: Double(x) + 0.37, y: Double(y) + 0.41)) }
    }
}

private func isNear(_ a: Double, _ b: Double, _ distance: Double = 1e-4) -> Bool { abs(a - b) < distance }

@Suite("Forms of shapes and values")
@MainActor
struct ShapeFormsTests {
    private let square = Path(CGRect(x: 5, y: 5, width: 20, height: 20))
    private let moved = Path(CGRect(x: 15, y: 15, width: 20, height: 20))

    @Test("Two areas are joined, cut and compared")
    func areas() {
        #expect(area(square) == 400)
        #expect(area(square.union(moved)) == 700)
        #expect(area(square.intersection(moved)) == 100)
        #expect(square.intersection(moved).boundingRect == CGRect(x: 15, y: 15, width: 10, height: 10))
        #expect(square.intersection(moved).elements.count == 5) // four corners, and closed
        #expect(area(square.subtracting(moved)) == 300)
        #expect(area(square.symmetricDifference(moved)) == 600)
        #expect(square.subtracting(square).isEmpty)
        #expect(area(square.union(square)) == 400)
        #expect(area(square.intersection(Path())) == 0)
        #expect(area(Path().union(square)) == 400)
    }

    @Test("A hole stays one, and edges that lie on each other go away")
    func holesAndEdges() {
        let ring = square.subtracting(Path(CGRect(x: 10, y: 10, width: 10, height: 10)))
        #expect(area(ring) == 300)
        #expect(!ring.contains(CGPoint(x: 15, y: 15)))
        let next = Path(CGRect(x: 25, y: 5, width: 10, height: 20))
        #expect(square.union(next).elements.count == 5)
        #expect(area(square.union(next)) == 600)
        // The same way twice is a hole only with the even-odd rule.
        var twice = square
        twice.addRect(CGRect(x: 10, y: 10, width: 10, height: 10))
        #expect(area(twice.normalized(eoFill: false)) == 400)
        #expect(area(twice.normalized()) == 300)
    }

    @Test("Circles too")
    func circles() {
        let circle = Path(ellipseIn: CGRect(x: 0, y: 0, width: 20, height: 20)), other = Path(ellipseIn: CGRect(x: 10, y: 0, width: 20, height: 20))
        let both = area(circle.intersection(other)), all = area(circle.union(other))
        #expect(abs(both - 123) < 8) // 2r² acos(1/2) - r²·√3/2
        #expect(both + all == area(circle) + area(other))
        #expect(area(circle.subtracting(other)) == area(circle) - both)
    }

    @Test("The parts of a line in an area and outside of it")
    func lines() {
        let line = Path { $0.move(to: CGPoint(x: -5, y: 15)); $0.addLine(to: CGPoint(x: 45, y: 15)) }
        #expect(line.lineIntersection(square).elements == [.move(to: LayoutPoint(x: 5, y: 15)), .line(to: LayoutPoint(x: 25, y: 15))])
        #expect(line.lineSubtraction(square).elements.count == 4)
    }

    @Test("A line as an area")
    func strokedPath() {
        let line = Path { $0.move(to: CGPoint(x: 10, y: 10)); $0.addLine(to: CGPoint(x: 30, y: 10)) }
        #expect(line.strokedPath(StrokeStyle(lineWidth: 4)).boundingRect == CGRect(x: 10, y: 8, width: 20, height: 4))
        #expect(line.strokedPath(StrokeStyle(lineWidth: 4, lineCap: .square)).boundingRect == CGRect(x: 8, y: 8, width: 24, height: 4))
        #expect(area(line.strokedPath(StrokeStyle(lineWidth: 4, dash: [5]))) == 40)
        // Corners are filled, and the middle isn't.
        #expect(area(square.strokedPath(StrokeStyle(lineWidth: 4))) == 24 * 24 - 16 * 16)
        #expect(area(square.strokedPath(StrokeStyle(lineWidth: 4, lineJoin: .bevel))) < 24 * 24 - 16 * 16)
    }

    @Test("Corners as Apple rounds them")
    func corners() {
        var path = Path()
        path.move(to: .zero)
        path.addArc(tangent1End: CGPoint(x: 10, y: 0), tangent2End: CGPoint(x: 10, y: 10), radius: 4)
        #expect(path.elements[1] == .line(to: LayoutPoint(x: 6, y: 0)))
        let end = path.currentPoint!
        #expect(isNear(Double(end.x), 10) && isNear(Double(end.y), 4))
        #expect(path.contains(CGPoint(x: 6.5, y: 0.4)) == false || path.boundingRect.maxX <= 10.001)

        let wide = Path(roundedRect: CGRect(x: 0, y: 0, width: 40, height: 20), cornerSize: CGSize(width: 20, height: 5))
        #expect(!wide.contains(CGPoint(x: 5, y: 0.5)))
        #expect(wide.contains(CGPoint(x: 0.5, y: 6)))
        #expect(Path(roundedRect: CGRect(x: 0, y: 0, width: 9, height: 9), cornerSize: .zero).elements.count == 1)
        let one = Path(roundedRect: CGRect(x: 0, y: 0, width: 20, height: 20), cornerRadii: RectangleCornerRadii(topLeading: 8))
        #expect(!one.contains(CGPoint(x: 1, y: 1)) && one.contains(CGPoint(x: 19, y: 19)))
    }

    @Test("forEach passes lines and curves with points of CoreGraphics")
    func elements() {
        var points: [CGPoint] = [], isClosed = false
        square.forEach { element in
            switch element {
            case .move(let to), .line(let to): points.append(to)
            case .closeSubpath: isClosed = true
            default: break
            }
        }
        #expect(points == [CGPoint(x: 5, y: 5), CGPoint(x: 25, y: 5), CGPoint(x: 25, y: 25), CGPoint(x: 5, y: 25)] && isClosed)
    }

    @Test("Shapes are combined in their frame, and styles have levels")
    func drawn() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        let on = true
        reconciler.mount(VStack {
            Rectangle().subtracting(Circle()).fill(.blue.secondary).frame(width: 20, height: 20)
            Circle().fill(on ? .tertiary : .quaternary).frame(width: 20, height: 20)
            Rectangle().fill(.linearGradient(colors: [.red, .blue], startPoint: .top, endPoint: .bottom)).frame(width: 9, height: 9)
            Text("a").clipShape(.rect(topLeadingRadius: 3)).clipShape(.capsule(style: .continuous)).background(Material.thin)
        })
        let commands = backend.findWidgets { $0.descriptor.properties.canvasCommands != nil }.compactMap { $0.descriptor.properties.canvasCommands }
        let first = try #require(commands.first)
        guard case .fill(let path, let color)? = first.first else { Issue.record("\(first)"); return }
        var corners = Path()
        corners.elements = path
        #expect(!corners.contains(CGPoint(x: 10, y: 10)) && corners.contains(CGPoint(x: 1, y: 1)))
        #expect(color.opacity == 0.5)
        let gradient = backend.findWidgets { $0.descriptor.properties.gradientStops?.count == 2 }
        #expect(gradient.count == 1)
        #expect(FillShapeStyle().tertiary.resolvedColorValue!.opacity < FillShapeStyle().resolvedColorValue!.opacity)
        withExtendedLifetime(reconciler) {}
    }

    @Test("A gradient is repeated as far as the path goes")
    func repeatedGradients() throws {
        let context = GraphicsContext()
        let shading = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [.red, .blue]), startPoint: CGPoint(x: 10, y: 0), endPoint: CGPoint(x: 20, y: 0), options: .mirror
        )
        context.fill(Path(CGRect(x: 0, y: 0, width: 30, height: 5)), with: shading)
        guard case .fillLinearGradient(_, let stops, let start, let end)? = context.commands.first else { Issue.record("no gradient"); return }
        #expect(start.x == 0 && end.x == 30)
        #expect(stops.map(\.color) == [ColorValue.blue, .red, .red, .blue, .blue, .red])
        let expected: [Double] = [0, 1.0 / 3, 1.0 / 3, 2.0 / 3, 2.0 / 3, 1]
        #expect(zip(stops, expected).allSatisfy { isNear($0.location, $1) })
    }

    @Test("Any matrix is made of what hosts can do")
    func matrices() {
        let matrices: [CGAffineTransform] = [
            CGAffineTransform(a: 1, b: 0.3, c: -0.5, d: 2, tx: 4, ty: 7), CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 0, ty: 0),
            CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 1, ty: 2),
        ]
        for matrix in matrices {
            var context = GraphicsContext()
            context.translateBy(x: 3, y: 4)
            context.transform = matrix
            context.fill(Path(CGRect(x: 0, y: 0, width: 1, height: 1)), with: .color(.red))
            var result = CGAffineTransform.identity
            for command in context.commands {
                switch command {
                case .translate(let x, let y): result = result.translatedBy(x: x, y: y)
                case .rotate(let angle): result = result.rotated(by: angle)
                case .scale(let x, let y): result = result.scaledBy(x: x, y: y)
                default: break
                }
            }
            let pairs: [(CGFloat, CGFloat)] = [(result.a, matrix.a), (result.b, matrix.b), (result.c, matrix.c), (result.d, matrix.d), (result.tx, matrix.tx), (result.ty, matrix.ty)]
            for (a, b) in pairs { #expect(isNear(Double(a), Double(b), 1e-9)) }
            #expect(context.transform == matrix)
        }
    }

    // The numbers are those of SwiftUI on macOS 27.

    @Test("Springs move as Apple's do")
    func springs() {
        let spring = Spring(mass: 1, stiffness: 100, damping: 10)
        #expect(isNear(spring.response, 0.62832) && isNear(spring.dampingRatio, 0.5) && isNear(spring.damping, 10) && isNear(spring.stiffness, 100))
        #expect(isNear(spring.value(target: 1.0, initialVelocity: 2, time: 0.1), 0.44700))
        #expect(isNear(spring.velocity(target: 1.0, initialVelocity: 2, time: 0.1), 5.58746))
        #expect(isNear(spring.force(target: 1.0, position: 0.2, velocity: 0.5), 75))
        let over = Spring(mass: 1, stiffness: 100, damping: 30, allowOverDamping: true)
        #expect(isNear(over.dampingRatio, 1.5) && isNear(over.value(target: 1.0, time: 0.1), 0.21335))
        #expect(Spring(mass: 1, stiffness: 100, damping: 30).dampingRatio == 1)
        #expect(isNear(Spring(settlingDuration: 1, dampingRatio: 0.5).response, 0.49408))

        var value = 0.0, velocity = 0.0
        for _ in 0..<10 { spring.update(value: &value, velocity: &velocity, target: 3, deltaTime: 0.01) }
        #expect(isNear(value, spring.value(target: 3, time: 0.1)) && isNear(velocity, spring.velocity(target: 3, time: 0.1)))
    }

    @Test("Colors of other color spaces are converted")
    func colors() {
        let environment = EnvironmentValues()
        #expect(Color(.displayP3, red: 1, green: 0.5, blue: 0).resolve(in: environment).description == "#FF7600FF")
        #expect(Color(.sRGBLinear, red: 0.5, green: 0.5, blue: 0).resolve(in: environment).description == "#BCBC00FF")
        #expect(Color(hue: 1.0 / 3, saturation: 1, brightness: 1, opacity: 0.5) == Color(red: 0, green: 1, blue: 0, opacity: 0.5))
        #expect(isNear(Double(Color.Resolved(red: 0.5, green: 0, blue: 0).linearRed), 0.21404))
    }

    @Test("Curves, angles, bindings and sizes")
    func values() {
        #expect(isNear(UnitCurve.easeIn.velocity(at: 0.1), 0.32418, 1e-3) && isNear(UnitCurve.easeInOut.velocity(at: 0.5), 1.72414, 1e-3))
        var angle = Angle()
        angle += .degrees(3)
        angle *= 2
        #expect(isNear((angle / 2 * 3).degrees, 9) && angle > .zero)
        #expect(ControlSize.mini < .large && ScrollPosition(idType: Int.self, edge: .top).edge == .top)

        var number = 1, optional: Int? = 2
        let base = Binding(get: { number }, set: { number = $0 }), other = Binding(get: { optional }, set: { optional = $0 })
        let toOptional: Binding<Int?> = Binding(base)
        toOptional.wrappedValue = 5
        toOptional.wrappedValue = nil
        #expect(number == 5)
        let unwrapped: Binding<Int>? = Binding(other)
        unwrapped?.wrappedValue = 7
        #expect(optional == 7)
        optional = nil
        #expect(unwrapped?.wrappedValue == 7)
        let none: Binding<Int>? = Binding(other)
        #expect(none.map(\.wrappedValue) == nil)
    }

    @Test("A transaction says when its animation is over")
    func completions() async throws {
        var done: [String] = []
        var transaction = Transaction(animation: .linear(duration: 600).logicallyComplete(after: 0.01))
        transaction.addAnimationCompletion { done.append("complete") }
        transaction.addAnimationCompletion(criteria: .removed) { done.append("removed") }
        withTransaction(transaction) {}
        #expect(done.isEmpty)
        for _ in 0..<200 where done.isEmpty { try await Task.sleep(nanoseconds: 10_000_000) }
        #expect(done == ["complete"])
    }

    @Test("A Text with a label for screen readers stays a Text")
    func labels() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            Text("3 km").accessibilityLabel("three kilometers").accessibilityHeading(.h2).bold()
            Text("in ") + Text("4 min").accessibilityLabel(Text("four minutes"))
        })
        let texts = backend.findWidgets { $0.descriptor.kind == .text }.map(\.descriptor.properties)
        #expect(texts.map(\.accessibilityLabel) == ["three kilometers", "in four minutes"])
        #expect(texts.first?.accessibilityTraits?.contains(.isHeader) == true)
        withExtendedLifetime(reconciler) {}
    }
}
