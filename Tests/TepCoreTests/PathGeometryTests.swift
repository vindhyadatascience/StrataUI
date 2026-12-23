import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore

/// The expected values are what Apple's SwiftUI gives.
@Suite("Path geometry")
@MainActor
struct PathGeometryTests {
    private func slice(_ start: Double, _ end: Double, clockwise: Bool) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 50, y: 50))
        path.addArc(center: CGPoint(x: 50, y: 50), radius: 40, startAngle: .degrees(start), endAngle: .degrees(end), clockwise: clockwise)
        return path
    }

    private func close(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) < 0.2 && abs(a.minY - b.minY) < 0.2 && abs(a.maxX - b.maxX) < 0.2 && abs(a.maxY - b.maxY) < 0.2
    }

    @Test("Arcs go the way that SwiftUI's do")
    func arcs() {
        let lowerRight = CGPoint(x: 65, y: 65), upperLeft = CGPoint(x: 35, y: 35)
        let part = slice(0, 90, clockwise: false), rest = slice(0, 90, clockwise: true)
        #expect(part.contains(lowerRight) && !part.contains(upperLeft))
        #expect(!rest.contains(lowerRight) && rest.contains(upperLeft))
        // The wire's "clockwise" is as seen on screen.
        guard case .arc(_, _, _, _, let turnsRight)? = part.elements.last else { Issue.record("no arc"); return }
        #expect(turnsRight)
        for full in [slice(0, 360, clockwise: true), slice(-90, 270, clockwise: false), slice(0, 450, clockwise: false)] {
            #expect(full.contains(lowerRight) && full.contains(upperLeft))
        }
        #expect(!slice(30, 30, clockwise: false).contains(upperLeft), "an empty slice is empty")
        let bezier = UIBezierPath()
        bezier.move(to: CGPoint(x: 50, y: 50))
        bezier.addArc(withCenter: CGPoint(x: 50, y: 50), radius: 40, startAngle: 0, endAngle: .pi / 2, clockwise: true)
        #expect(bezier.path.contains(lowerRight) && !bezier.path.contains(upperLeft))
        var relative = Path()
        relative.addRelativeArc(center: CGPoint(x: 50, y: 50), radius: 40, startAngle: .degrees(0), delta: .degrees(90))
        #expect(relative.contains(CGPoint(x: 75, y: 75)) && !relative.contains(upperLeft))
    }

    @Test("Paths are moved, joined, measured and trimmed")
    func operations() {
        let box = Path(CGRect(x: 0, y: 0, width: 10, height: 20))
        #expect(close(box.offsetBy(dx: 5, dy: 6).boundingRect, CGRect(x: 5, y: 6, width: 10, height: 20)))
        #expect(close(box.applying(CGAffineTransform(rotationAngle: .pi / 2)).boundingRect, CGRect(x: -20, y: 0, width: 20, height: 10)))
        var joined = Path(ellipseIn: CGRect(x: 0, y: 0, width: 10, height: 10))
        joined.addPath(box, transform: CGAffineTransform(translationX: 100, y: 0))
        #expect(joined.contains(CGPoint(x: 5, y: 5)) && joined.contains(CGPoint(x: 105, y: 15)))
        #expect(!joined.contains(CGPoint(x: 0.5, y: 0.5)), "outside the ellipse, though inside its box")
        #expect(!Path(roundedRect: CGRect(x: 0, y: 0, width: 20, height: 20), cornerRadius: 8).contains(CGPoint(x: 1, y: 1)))
        var ring = Path(CGRect(x: 0, y: 0, width: 30, height: 30))
        ring.addRect(CGRect(x: 10, y: 10, width: 10, height: 10))
        #expect(ring.contains(CGPoint(x: 15, y: 15)) && !ring.contains(CGPoint(x: 15, y: 15), eoFill: true))
        let half = Path(CGRect(x: 0, y: 0, width: 10, height: 10)).trimmedPath(from: 0, to: 0.5)
        #expect(half.elements == [.move(to: LayoutPoint(x: 0, y: 0)), .line(to: LayoutPoint(x: 10, y: 0)), .line(to: LayoutPoint(x: 10, y: 10))])
        #expect(half.currentPoint == CGPoint(x: 10, y: 10) && Path().currentPoint == nil)
    }

    @Test("What is outside of a turned or moved view stays as it is")
    func order() {
        let backend = MockBackend()
        Reconciler(backend: backend).mount(VStack {
            Text("a").rotationEffect(.degrees(90), anchor: .topLeading).frame(width: 60, height: 40)
            Text("b").offset(x: 5).background(Color.red)
            Text("c").rotationEffect(.degrees(90)).scaleEffect(x: 2, y: 1)
            Text("d").frame(width: 60, height: 40).rotationEffect(.degrees(90))
        })
        let all = backend.findWidgets(where: { _ in true })
        func inner(_ text: String) -> MockBackend.WidgetRecord? { all.first { $0.descriptor.properties.text == text } }
        func outer(_ text: String) -> WidgetProperties? {
            all.first { record in inner(text).map { record.children.contains($0.handle) } == true }?.descriptor.properties
        }
        #expect(inner("a")?.descriptor.properties.rotationDegrees == 90 && outer("a")?.rotationDegrees == nil && outer("a")?.frame?.width == 60)
        #expect(inner("a")?.descriptor.properties.transformAnchor == .topLeading)
        #expect(inner("b")?.descriptor.properties.offsetX == 5 && outer("b")?.backgroundColor != nil && outer("b")?.offsetX == nil)
        #expect(inner("c")?.descriptor.properties.rotationDegrees == 90 && outer("c")?.scaleX == 2)
        #expect(inner("d")?.descriptor.properties.rotationDegrees == 90 && inner("d")?.descriptor.properties.frame?.width == 60, "one widget will do")
    }

    @Test("Rotation, scale and transforms keep their anchor")
    func anchors() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            Text("a").rotationEffect(.degrees(90), anchor: .topLeading)
            Text("b").scaleEffect(0.5, anchor: .bottomTrailing)
            Text("c").transformEffect(CGAffineTransform(rotationAngle: .pi / 2).translatedBy(x: 10, y: 0))
        })
        func properties(_ text: String) -> WidgetProperties? {
            backend.findWidgets(where: { $0.descriptor.properties.text == text }).first?.descriptor.properties
        }
        #expect(properties("a")?.transformAnchor == .topLeading && properties("a")?.rotationDegrees == 90)
        #expect(properties("b")?.transformAnchor == .bottomTrailing && properties("b")?.scaleX == 0.5)
        let moved = properties("c")
        #expect(moved?.transformAnchor == .topLeading)
        #expect(abs((moved?.rotationDegrees ?? 0) - 90) < 0.001 && abs((moved?.offsetY ?? 0) - 10) < 0.001 && abs((moved?.offsetX ?? 1)) < 0.001)
        #expect(abs((moved?.scaleX ?? 0) - 1) < 0.001 && abs((moved?.scaleY ?? 0) - 1) < 0.001)
    }
}

private struct Triangle: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

@Suite("Shapes are drawn as they are")
@MainActor
struct ShapeDrawingTests {
    private func commands(_ view: some View) -> [CanvasDrawCommand] {
        let backend = MockBackend()
        Reconciler(backend: backend).mount(view)
        return backend.findWidgets(where: { $0.descriptor.kind == .canvas }).first?.descriptor.properties.canvasCommands ?? []
    }

    @Test("An app's own shape is drawn from its path, at its size")
    func custom() {
        let corners: [Path.Element] = [
            .move(to: LayoutPoint(x: 20, y: 0)), .line(to: LayoutPoint(x: 40, y: 30)), .line(to: LayoutPoint(x: 0, y: 30)), .closeSubpath,
        ]
        #expect(commands(Triangle().fill(.red).frame(width: 40, height: 30)) == [.fill(path: corners, color: Color.red.value)])
        #expect(commands(Triangle().foregroundStyle(.blue).frame(width: 40, height: 30)) == [.fill(path: corners, color: Color.blue.value)])
        #expect(commands(Triangle().frame(width: 40, height: 30)) == [.fill(path: corners, color: .primary)])
    }

    @Test("Shapes and canvases without a frame are drawn at the size that they get")
    func measured() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        var drawn: [CGSize] = []
        reconciler.mount(VStack {
            Triangle().fill(.red)
            Canvas { _, size in drawn.append(size) }
        })
        for host in backend.findWidgets(where: { $0.descriptor.properties.gestureKind == "geometry" }) {
            backend.layOut(host.handle, size: CGSize(width: 200, height: 100))
        }
        #expect(drawn.last == CGSize(width: 200, height: 100))
        let path = backend.findWidgets(where: { $0.descriptor.kind == .canvas }).compactMap { $0.descriptor.properties.canvasCommands?.first }.first
        guard case .fill(let elements, _)? = path else { Issue.record("nothing drawn"); return }
        #expect(elements.first == .move(to: LayoutPoint(x: 100, y: 0)))
    }

    @Test("Rings, dashes and circles in wide frames keep their form")
    func builtIn() {
        let ring = commands(Circle().trim(from: 0, to: 0.25).stroke(.red, lineWidth: 10).frame(width: 100, height: 100))
        guard case .stroke(let elements, _, 10, _, nil)? = ring.first else { Issue.record("no ring"); return }
        var arc = Path()
        for case .move(let p) in elements { arc.move(to: p) }
        for case .line(let p) in elements { arc.addLine(to: p) }
        // The lower right quarter, with the line inside the frame.
        let box = arc.boundingRect
        #expect(abs(box.minX - 50) < 0.3 && abs(box.maxX - 95) < 0.3 && abs(box.minY - 50) < 0.3 && abs(box.maxY - 95) < 0.3)
        guard case .stroke(_, _, _, [4, 2], nil)? = commands(Circle().stroke(.red, style: StrokeStyle(lineWidth: 2, dash: [4, 2])).frame(width: 50, height: 50)).first
        else { Issue.record("no dashes"); return }
        guard case .fill(let circle, _)? = commands(Circle().fill(.red).frame(width: 60, height: 40)).first, case .ellipse(let r)? = circle.first
        else { Issue.record("no circle"); return }
        #expect(r.size.width == 40 && r.size.height == 40 && r.origin.x == 10)
        #expect(commands(Circle().fill(.red).frame(width: 40, height: 40)).isEmpty, "a native round box will do")
    }

    @Test("clipShape sends the outline of an app's own shape, at the size that the view gets")
    func clip() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            Text("t").padding(3).clipShape(Triangle()).padding(5).background(.blue)
        )
        func host() throws -> WidgetDescriptor {
            try #require(backend.findWidgets(where: { $0.descriptor.properties.gestureKind == "geometry" }).first).descriptor
        }
        let handle = try #require(backend.findWidgets(where: { $0.descriptor.properties.gestureKind == "geometry" }).first).handle
        #expect(try host().properties.clipPath == nil)
        backend.layOut(handle, size: CGSize(width: 80, height: 40))
        #expect(try host().properties.clipPath?.first == .move(to: LayoutPoint(x: 40, y: 0)))
        backend.layOut(handle, size: CGSize(width: 20, height: 40))
        #expect(try host().properties.clipPath?.first == .move(to: LayoutPoint(x: 10, y: 0)))
        // What is inside is clipped, what is outside isn't.
        #expect(try host().properties.padding == nil && host().properties.backgroundColor == nil)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "t" }).first?.descriptor.properties.padding?.top == 3)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.backgroundColor != nil }).first?.descriptor.properties.padding?.top == 5)
        let json = String(decoding: try JSONEncoder().encode(WireWidgetPayload(descriptor: host())), as: UTF8.self)
        #expect(json.contains(#""clipPath":["#))
        withExtendedLifetime(reconciler) {}
    }

    @Test("A shape without a fill has the foreground color")
    func foreground() {
        let backend = MockBackend()
        Reconciler(backend: backend).mount(VStack {
            Rectangle().foregroundStyle(.blue)
            VStack { Capsule() }.foregroundStyle(.green)
            RoundedRectangle(cornerRadius: 4)
            Rectangle().stroke(.red)
            Text("t").clipShape(Circle())
        })
        let shapes = backend.findWidgets(where: { $0.descriptor.kind == .shape }).sorted { $0.handle.rawValue < $1.handle.rawValue }.map(\.descriptor.properties)
        #expect(shapes.map(\.color) == [Color.blue.value, Color.green.value, .primary, nil])
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "t" }).first?.descriptor.properties.shapeKind == "circle")
    }
}
