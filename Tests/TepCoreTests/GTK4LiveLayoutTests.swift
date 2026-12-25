#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

private enum Mark: AlignmentID { static func defaultValue(in context: ViewDimensions) -> CGFloat { context.width * 0.75 } }
private enum Middle: AlignmentID { static func defaultValue(in context: ViewDimensions) -> CGFloat { context.height * 0.5 } }
private extension HorizontalAlignment { static let mark = HorizontalAlignment(Mark.self) }
private extension Alignment { static let marks = Alignment(horizontal: .mark, vertical: VerticalAlignment(Middle.self)) }

private struct AlignmentCases: View {
    private let red = Color(red: 1, green: 0, blue: 0), green = Color(red: 0, green: 1, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
    var body: some View {
        VStack(spacing: 40) {
            red.frame(width: 40, height: 40).frame(width: 200, height: 60, alignment: .marks).background(blue).named("frame")
            red.frame(width: 100, height: 60).overlay(alignment: .marks) { green.frame(width: 20, height: 20) }.named("overlay")
            red.frame(width: 40, height: 40).background(alignment: .marks) { green.frame(width: 80, height: 20) }
                .frame(width: 160, height: 60).background(blue).named("behind")
            AnyLayout(VStackLayout(alignment: .mark, spacing: 0)).callAsFunction {
                red.frame(width: 40, height: 30)
                green.frame(width: 80, height: 30)
            }
            .background(blue).named("layout")
        }
    }
}

private struct LayoutCases: View {
    private let red = Color(red: 1, green: 0, blue: 0), green = Color(red: 0, green: 1, blue: 0), blue = Color(red: 0, green: 0, blue: 1)

    var body: some View {
        VStack(spacing: 4) {
            VStack(spacing: 0) { red }.padding(.leading, 30).frame(width: 150, height: 40).background(blue).named("padding")
            VStack(alignment: .leading, spacing: 0) { red.frame(width: 40, height: 20); green.frame(width: 80, height: 20) }
                .frame(width: 200, height: 40).background(blue).named("stack")
            HStack(spacing: 0) {
                Text("Several long words that give way").background(red)
                Text("These stay whole").fixedSize(horizontal: true, vertical: false).background(green)
            }
            .frame(width: 180).background(blue).named("fixed")
            red.aspectRatio(1, contentMode: .fit).overlay(alignment: .leading) { GeometryReader { _ in green }.frame(width: 10) }
                .frame(width: 80, height: 160).background(blue).named("meter")
            red.frame(width: 40, height: 20).overlay { green.frame(width: 60, height: 60) }
                .frame(width: 100, height: 100).background(blue).named("larger")
            red.frame(width: 80, height: 60).overlay { Text("Several words here") }.named("words")
        }
    }
}

private extension View {
    func named(_ name: String) -> some View { VStack(spacing: 0) { self }.accessibilityIdentifier(name) }
}

extension GTK4LiveBackendTests {
    @Test("Frames, padding, fixed sizes and overlays: the layout cases of docs/conformance/layout.md")
    func liveLayoutCases() async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(LayoutCases())
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 300, height: 600) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            @MainActor func colors(_ name: String, _ places: (Double, Double)...) -> String {
                guard let handle = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == name })?.key else { return "none" }
                return places.map { place in
                    switch backend.liveColor(of: handle, x: place.0, y: place.1) {
                    case 0xFF0000: "red"
                    case 0x00FF00: "green"
                    case 0x0000FF: "blue"
                    case let other: String(other ?? -1, radix: 16)
                    }
                }.joined(separator: " ")
            }
            @MainActor func size(_ text: String) -> CGSize {
                backend.liveWidgets.first { $0.value.properties.text == text }.flatMap { backend.liveSize(of: $0.key) } ?? .zero
            }
            for (name, width, height) in [("padding", 150.0, 40.0), ("stack", 200, 40), ("meter", 80, 160), ("larger", 100, 100), ("words", 80, 60)] {
                let handle = try? #require(backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == name }).key
                #expect(handle.flatMap { backend.liveSize(of: $0) } == CGSize(width: width, height: height), "\(name)")
            }
            #expect(colors("padding", (0.1, 0.5), (0.25, 0.5), (0.97, 0.5)) == "blue red red")
            #expect(colors("stack", (0.2, 0.25), (0.4, 0.25), (0.6, 0.25), (0.6, 0.75), (0.8, 0.75)) == "blue red blue green blue")
            #expect(size("These stay whole").height < size("Several long words that give way").height)
            #expect(colors("fixed", (0.99, 0.42), (0.99, 0.1), (0.35, 0.97)) == "green blue red")
            #expect(colors("meter", (0.05, 0.2), (0.05, 0.3), (0.05, 0.7), (0.05, 0.8), (0.5, 0.5)) == "blue green green blue red")
            #expect(colors("larger", (0.1, 0.5), (0.25, 0.25), (0.75, 0.75), (0.9, 0.5)) == "blue green green blue")
            #expect(size("Several words here").width <= 80 && size("Several words here").height > 25)
        }
    }

    @Test("Alignments of an app place views in frames, overlays, backgrounds and layouts")
    func liveAlignmentCases() async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(AlignmentCases())
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 300, height: 600) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            @MainActor func colors(_ name: String, _ places: (Double, Double)...) -> String {
                guard let handle = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == name })?.key else { return "none" }
                return places.map { place in
                    switch backend.liveColor(of: handle, x: place.0, y: place.1) {
                    case 0xFF0000: "red"
                    case 0x00FF00: "green"
                    case 0x0000FF: "blue"
                    case let other: String(other ?? -1, radix: 16)
                    }
                }.joined(separator: " ")
            }
            #expect(colors("frame", (0.55, 0.5), (0.65, 0.5), (0.75, 0.5), (0.85, 0.5)) == "blue red red blue")
            #expect(colors("overlay", (0.5, 0.5), (0.7, 0.5), (0.9, 0.5), (0.7, 0.2)) == "red green red red")
            #expect(colors("behind", (0.1, 0.5), (0.25, 0.5), (0.5, 0.5), (0.66, 0.5), (0.75, 0.5)) == "blue green red green blue")
            #expect(colors("layout", (0.2, 0.25), (0.5, 0.25), (0.95, 0.25), (0.1, 0.75)) == "blue red blue green")
        }
    }

    @Test("A canvas measures texts as it draws them, and a renderer's characters are where the text is")
    func liveTextRenderer() async throws {
        struct EachCharacter: TextRenderer {
            struct Faint: TextAttribute {}
            func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
                for line in layout {
                    for run in line {
                        for slice in run {
                            var one = ctx
                            if run[Faint.self] != nil { one.opacity = 0.5 }
                            one.draw(slice)
                        }
                    }
                }
            }
        }
        struct Shown: View {
            private let red = Color(red: 1, green: 0, blue: 0), green = Color(red: 0, green: 1, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
            var body: some View {
                VStack(spacing: 20) {
                    (Text(verbatim: "██").foregroundColor(red) + Text(verbatim: "██").foregroundColor(green)).font(.system(size: 40))
                        .textRenderer(EachCharacter()).background(blue).named("characters")
                    (Text(verbatim: "██").foregroundColor(red) + Text(verbatim: "██").foregroundColor(red).customAttribute(EachCharacter.Faint()))
                        .font(.system(size: 40)).textRenderer(EachCharacter()).background(Color.white).named("faint")
                    Canvas { context, size in
                        let text = context.resolve(Text(verbatim: "███").font(.system(size: 30)).foregroundColor(red))
                        let measured = text.measure(in: size)
                        context.fill(Path(CGRect(x: 0, y: 0, width: measured.width, height: size.height)), with: .color(green))
                        context.draw(text, at: CGPoint(x: 0, y: size.height / 2), anchor: .leading)
                    }
                    .frame(width: 200, height: 100).background(blue).named("measured")
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let long = CanvasText(runs: [.init(text: "one twö three", size: 20), .init(text: " 👋🏽 four", size: 30)])
        let wide = try #require(backend.layout(long))
        #expect(wide.lines.count == 1)
        #expect(wide.lines[0].characters == 0..<20)
        #expect(zip(wide.lines[0].edges, wide.lines[0].edges.dropFirst()).allSatisfy { $0 < $1 })
        #expect(abs((wide.lines[0].edges.last ?? 0) - wide.width) < 0.5)
        var narrow = long
        narrow.width = wide.width / 2
        let broken = try #require(backend.layout(narrow))
        #expect(broken.lines.count >= 2)
        #expect(broken.lines.allSatisfy { $0.width <= wide.width / 2 + 0.5 })
        #expect(broken.lines.last?.characters.upperBound == 20)
        narrow.lineLimit = 1
        #expect(backend.layout(narrow)?.isTruncated == true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Shown())
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 400, height: 400) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            @MainActor func colors(_ name: String, _ places: (Double, Double)...) -> [Int] {
                guard let handle = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == name })?.key else { return [] }
                return places.map { backend.liveColor(of: handle, x: $0.0, y: $0.1) ?? -1 }
            }
            #expect(colors("characters", (0.1, 0.5), (0.45, 0.5), (0.55, 0.5), (0.95, 0.5)) == [0xFF0000, 0xFF0000, 0x00FF00, 0x00FF00])
            let faint = colors("faint", (0.2, 0.5), (0.8, 0.5))
            #expect(faint.first == 0xFF0000)
            #expect(faint.last.map { $0 >> 16 == 0xFF && (0x70...0x90).contains($0 & 0xFF) } == true, "\(faint)")
            // The text covers all of the width that was measured.
            let row = (0..<200).map { colors("measured", ((Double($0) + 0.5) / 200, 0.5))[0] }, above = (0..<200).map { colors("measured", ((Double($0) + 0.5) / 200, 0.02))[0] }
            let drawn = row.lastIndex(of: 0xFF0000) ?? 0, measured = above.lastIndex(of: 0x00FF00) ?? -9
            #expect(abs(drawn - measured) <= 1, "\(drawn) \(measured)")
        }
    }

    @Test("A canvas blurs, casts shadows, mixes colors and cuts out as Apple's does")
    func liveCanvasLayers() async throws {
        typealias Draw = @MainActor (inout GraphicsContext) -> Void
        let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
        let half = Path(CGRect(x: 0, y: 0, width: 50, height: 100)), box = Path(CGRect(x: 30, y: 30, width: 40, height: 40))
        // The numbers were read from Apple's canvas, in front of white.
        let cases: [(name: String, draw: Draw, expected: [(Double, Double, Int)])] = [
            ("blur", { $0.addFilter(.blur(radius: 10)); $0.fill(half, with: .color(blue)) },
             [(40.5, 50, 0x2929FF), (45.5, 50, 0x5252FF), (60.5, 50, 0xDEDEFF), (90, 50, 0xFFFFFF)]),
            ("shadow", { $0.addFilter(.shadow(color: red, radius: 0, x: 10, y: 10)); $0.fill(box, with: .color(blue)) },
             [(50, 50, 0x0000FF), (75, 75, 0xFF0000), (25, 25, 0xFFFFFF)]),
            ("above", { $0.addFilter(.shadow(color: red, radius: 0, x: 10, y: 10, options: .shadowAbove)); $0.fill(box, with: .color(blue)) },
             [(50, 50, 0xFF0000), (35, 35, 0x0000FF)]),
            ("around", { $0.addFilter(.shadow(color: red, radius: 0, x: 10, y: 10, options: .invertsAlpha)); $0.fill(box, with: .color(blue)) },
             [(25, 25, 0xFF0000), (50, 50, 0x0000FF), (75, 75, 0xFFFFFF)]),
            ("threshold", {
                $0.addFilter(.alphaThreshold(min: 0.5, color: red))
                $0.addFilter(.blur(radius: 10))
                $0.fill(half, with: .color(blue))
            }, [(45, 50, 0xFF0000), (55, 50, 0xFFFFFF)]),
            ("contrast", {
                $0.addFilter(.contrast(3))
                $0.addFilter(.brightness(0.3))
                $0.fill(box, with: .color(Color(red: 0.2, green: 0.4, blue: 0.6)))
            }, [(50, 50, 0x80FFFF)]),
            ("multiply", {
                $0.fill(half, with: .color(Color(red: 1, green: 1, blue: 0)))
                $0.blendMode = .multiply
                $0.fill(box, with: .color(Color(red: 0.5, green: 0.5, blue: 1)))
            }, [(40, 50, 0x808000), (60, 50, 0x8080FF), (10, 50, 0xFFFF00)]),
            ("layer", {
                $0.opacity = 0.5
                $0.drawLayer { layer in
                    layer.fill(half, with: .color(blue))
                    layer.fill(box, with: .color(red))
                }
            }, [(40, 50, 0xFF8080), (10, 50, 0x8080FF)]),
            ("mask", {
                $0.clipToLayer(opacity: 0.5) { $0.fill(box, with: .color(red)) }
                $0.fill(half, with: .color(blue))
            }, [(40, 50, 0x8080FF), (10, 50, 0xFFFFFF), (60, 50, 0xFFFFFF)]),
            ("inverse", {
                $0.clip(to: Path(ellipseIn: CGRect(x: 30, y: 30, width: 40, height: 40)), options: .inverse)
                $0.fill(Path(CGRect(x: 0, y: 0, width: 100, height: 100)), with: .color(blue))
            }, [(50, 50, 0xFFFFFF), (32, 32, 0x0000FF)]),
            ("turned", {
                $0.translateBy(x: 50, y: 50)
                $0.rotate(by: .degrees(90))
                $0.addFilter(.shadow(color: red, radius: 0, x: 20, y: 0))
                $0.fill(Path(CGRect(x: -10, y: -10, width: 20, height: 20)), with: .color(blue))
            }, [(50, 50, 0x0000FF), (50, 75, 0xFF0000), (75, 50, 0xFFFFFF)]),
        ]
        struct Shown: View {
            let cases: [(name: String, draw: Draw)]
            var body: some View {
                VStack(spacing: 0) {
                    ForEach(0..<4, id: \.self) { row in
                        HStack(spacing: 0) {
                            ForEach(cases.indices.filter { $0 / 3 == row }, id: \.self) { index in
                                Canvas { context, _ in cases[index].draw(&context) }
                                    .frame(width: 100, height: 100).background(Color(red: 1, green: 1, blue: 1)).named(cases[index].name)
                            }
                        }
                    }
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Shown(cases: cases.map { ($0.name, $0.draw) }))
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 400, height: 460) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            for (name, _, expected) in cases {
                guard let handle = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == name })?.key else {
                    Issue.record("no \(name)")
                    continue
                }
                for (x, y, color) in expected {
                    let found = backend.liveColor(of: handle, x: x / 100, y: y / 100) ?? 0
                    let isNear = [16, 8, 0].allSatisfy { shift in abs((found >> shift) & 255 - (color >> shift) & 255) <= 8 }
                    #expect(isNear, "\(name) at \(x), \(y): \(String(found, radix: 16)), not \(String(color, radix: 16))")
                }
            }
        }
    }

    @Test("A style has shadows around it and inside, and a color a soft gradient")
    func liveStyleEffects() async throws {
        let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1), black = Color(red: 0, green: 0, blue: 0)
        let cases: [(name: String, style: AnyShapeStyle, side: CGFloat, expected: [(Double, Double, Int)])] = [
            ("drop", blue.shadow(.drop(color: red, radius: 0, x: 10, y: 10)), 40, [(50, 50, 0x0000FF), (75, 75, 0xFF0000), (25, 25, 0xFFFFFF)]),
            ("clear", blue.opacity(0.5).shadow(.drop(color: red, radius: 0, x: 10, y: 10)), 40, [(50, 50, 0x8080FF), (75, 75, 0xFF8080)]),
            ("soft", blue.shadow(.drop(color: black, radius: 10)), 40, [(50, 50, 0x0000FF), (72.5, 50, 0x9F9F9F), (80.5, 50, 0xDCDCDC)]),
            ("inner", blue.shadow(.inner(color: red, radius: 0, x: 10, y: 10)), 40,
             [(35, 50, 0xFF0000), (50, 35, 0xFF0000), (60, 60, 0x0000FF), (75, 75, 0xFFFFFF)]),
            ("two", AnyShapeStyle(blue.shadow(.drop(color: red, radius: 0, x: 10)).shadow(.drop(color: black, radius: 0, y: 10))), 40,
             [(50, 50, 0x0000FF), (75, 50, 0xFF0000), (50, 75, 0x000000), (75, 75, 0xFFFFFF)]),
            ("gradient", AnyShapeStyle(black.gradient), 100, [(50, 0.5, 0x333333), (50, 40, 0x161616), (50, 80, 0x000000)]),
            ("light", AnyShapeStyle(Color(red: 0.8, green: 0.8, blue: 0.8).gradient), 100, [(50, 10, 0xCCCCCC), (50, 98, 0xB7B7B7)]),
        ]
        struct Shown: View {
            let cases: [(name: String, style: AnyShapeStyle, side: CGFloat)]
            var body: some View {
                VStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { row in
                        HStack(spacing: 0) {
                            ForEach(cases.indices.filter { $0 / 3 == row }, id: \.self) { index in
                                ZStack {
                                    Color(red: 1, green: 1, blue: 1)
                                    Rectangle().fill(cases[index].style).frame(width: cases[index].side, height: cases[index].side)
                                }
                                .frame(width: 100, height: 100).named(cases[index].name)
                            }
                        }
                    }
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Shown(cases: cases.map { ($0.name, $0.style, $0.side) }))
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 400, height: 360) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            for (name, _, _, expected) in cases {
                guard let handle = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == name })?.key else {
                    Issue.record("no \(name)")
                    continue
                }
                for (x, y, color) in expected {
                    let found = backend.liveColor(of: handle, x: x / 100, y: y / 100) ?? 0
                    let isNear = [16, 8, 0].allSatisfy { shift in abs((found >> shift) & 255 - (color >> shift) & 255) <= 8 }
                    #expect(isNear, "\(name) at \(x), \(y): \(String(found, radix: 16)), not \(String(color, radix: 16))")
                }
            }
        }
    }

    @Test("An editor shows the attributes of its text, also of what is typed")
    func liveRichText() async throws {
        final class Page: ObservableObject {
            @Published var text = AttributedString("██")
            @Published var selection = AttributedTextSelection()
        }
        struct Editor: View {
            @ObservedObject var page: Page
            var body: some View { TextEditor(text: $page.text, selection: $page.selection).frame(width: 400, height: 120).named("editor") }
        }
        let page = Page()
        page.text.foregroundColor = Color(red: 1, green: 0, blue: 0)
        page.text.font = .system(size: 80)
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Editor(page: page))
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 420, height: 200) {
            @MainActor func shows(_ expected: [String]) async -> Bool {
                for _ in 0..<200 {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    if colors() == expected { return true }
                    try? await Task.sleep(for: .milliseconds(17))
                }
                return false
            }
            /// The colors from left to right, each once.
            @MainActor func colors() -> [String] {
                guard let handle = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == "editor" })?.key else { return [] }
                let row = (0..<200).compactMap { backend.liveColor(of: handle, x: (Double($0) + 0.5) / 200, y: 0.45) }
                return row.reduce(into: [String]()) { names, color in
                    // In a window that isn't in front, the desktop dims text.
                    let name = [0xFF0000, 0xFF7F7F].contains(color) ? "red" : [0x00FF00, 0x7FFF7F].contains(color) ? "green" : nil
                    if let name, names.last != name { names.append(name) }
                }
            }
            #expect(await shows(["red"]), "\(colors())")
            guard let editor = backend.liveWidgets.first(where: { $0.value.kind == .textEditor })?.key else { Issue.record("no editor"); return }
            page.selection = AttributedTextSelection(insertionPoint: page.text.endIndex)
            page.text.transformAttributes(in: &page.selection) { $0.foregroundColor = Color(red: 0, green: 1, blue: 0) }
            backend.liveTypeText("█", into: editor)
            #expect(await shows(["red", "green"]), "\(colors())")
            #expect(String(page.text.characters) == "███")
            #expect(page.text.runs.count == 2)
        }
    }

    @Test("The find bar brings a match into view and marks the others")
    func liveFinding() async throws {
        final class Page: ObservableObject {
            @Published var text = "needle" + String(repeating: "\nhay", count: 60) + "\nneedle needle"
            @Published var isFinding = false
        }
        struct Root: View {
            @ObservedObject var page: Page
            var body: some View { TextEditor(text: $page.text).named("editor").findNavigator(isPresented: $page.isFinding).frame(width: 500, height: 220) }
        }
        let page = Page()
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Root(page: page))
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 520, height: 260) {
            @MainActor func becomes(_ isSo: () -> Bool) async -> Bool {
                for _ in 0..<200 {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    if isSo() { return true }
                    try? await Task.sleep(for: .milliseconds(17))
                }
                return false
            }
            @MainActor func handle(_ isIt: (WidgetDescriptor) -> Bool) -> WidgetHandle? { backend.liveWidgets.first { isIt($0.value) }?.key }
            /// How many yellow places a grid over the editor finds.
            @MainActor func yellow() -> Int {
                guard let editor = handle({ $0.properties.accessibilityIdentifier == "editor" }) else { return 0 }
                return (0..<40).reduce(0) { count, y in
                    count + (0..<50).filter { x in
                        // A window that isn't in front blends the marks with its background, light or dark. That keeps the
                        // proportions: from red to green is a fifth of from green to blue, and much more in the current one's orange.
                        let color = backend.liveColor(of: editor, x: (Double(x) + 0.5) / 200, y: (Double(y) + 0.5) / 40) ?? 0
                        let (red, green, blue) = (color >> 16 & 0xFF, color >> 8 & 0xFF, color & 0xFF)
                        return red >= green && green - blue >= 0x20 && green - blue > 3 * (red - green)
                    }.count
                }
            }
            /// The colors there are, for the message.
            @MainActor func seen() -> [String] {
                guard let editor = handle({ $0.kind == .textEditor }) else { return [] }
                let colors = (0..<2000).map { backend.liveColor(of: editor, x: (Double($0 % 50) + 0.5) / 200, y: (Double($0 / 50) + 0.5) / 40) ?? -1 }
                return Dictionary(grouping: colors) { $0 }.sorted { $0.value.count > $1.value.count }.prefix(6).map { "\(String($0.key, radix: 16)): \($0.value.count)" }
            }
            page.isFinding = true
            #expect(await becomes { handle { $0.properties.placeholder == "Find" } != nil })
            guard let field = handle({ $0.properties.placeholder == "Find" }), let editor = handle({ $0.kind == .textEditor }) else { Issue.record("no bar"); return }
            #expect(await becomes { backend.liveHasFocus(field) }, "the field should have the focus")
            backend.emitNativeTextEdit(for: field, text: "needle")
            #expect(await becomes { backend.liveTextSelection(of: editor) == 0..<6 })
            // The others are far down.
            #expect(yellow() == 0)
            guard let next = handle({ $0.properties.accessibilityLabel == "Next" }) else { Issue.record("no button"); return }
            backend.emitNativeClick(for: next)
            let last = 6 + 60 * 4 + 1
            #expect(await becomes { backend.liveTextSelection(of: editor) == last..<(last + 6) })
            #expect(await becomes { yellow() > 0 }, "the last line should be in view, with a mark: \(backend.liveTextScroll(of: editor)), \(seen())")
        }
    }

    @Test("A selection that was scrolled to stays in view as the editor gets smaller right after, as when a bar opens over it")
    func liveSelectionInSmallerEditor() async throws {
        final class Page: ObservableObject { @Published var height = 210.0 }
        struct Root: View {
            @ObservedObject var page: Page
            var body: some View {
                TextEditor(text: .constant(String(repeating: "hay\n", count: 61) + "needle")).frame(width: 300, height: page.height)
            }
        }
        let page = Page(), backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Root(page: page))
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 320, height: 260) {
            @MainActor func turn(_ count: Int) async {
                for _ in 0..<count {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(17))
                }
            }
            await turn(15)
            guard let editor = backend.liveWidgets.first(where: { $0.value.kind == .textEditor })?.key,
                  let view = tepui_text_editor_get_view(backend.nativePointers[editor]) else { Issue.record("no editor"); return }
            tepui_set_text_selection(view, 200, 200)
            await turn(4)
            page.height = 118
            await turn(40)
            let scroll = backend.liveTextScroll(of: editor)
            #expect(scroll.most > 0 && scroll.cursor > 0)
            // The line is above the lower edge.
            var top = 0.0, bottom = 0.0
            tepui_harness_text_visible(view, &top, &bottom)
            #expect(scroll.cursor >= top && scroll.cursor + 10 <= bottom, "\(scroll) in \(top) to \(bottom)")
        }
    }

    @Test("Text fields are round, plain, or capsules")
    func liveFieldShapes() async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            TextField("round", text: .constant(""))
            TextField("capsule", text: .constant("")).textInputBorderShape(.capsule)
            SecureField("plain", text: .constant("")).textFieldStyle(.plain)
        }.frame(width: 300).padding(20))
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 360, height: 200) {
            /// Whether the field is drawn differently in its middle, a few points in from the corner, and at the very corner.
            @MainActor func filled(_ name: String) -> [Bool] {
                guard let field = backend.liveWidgets.first(where: { $0.value.properties.placeholder == name })?.key else { return [] }
                let size = backend.liveSize(of: field)
                guard size.height > 0 else { return [] }
                func color(_ x: Double, _ y: Double) -> Int? { backend.liveColor(of: field, x: x / size.width, y: y / size.height) }
                let corner = color(0, 0)
                return [color(size.width - 60, size.height / 2) != corner, color(3.2, 3.2) != corner]
            }
            for _ in 0..<200 where filled("round") != [true, true] {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(17))
            }
            #expect(filled("round") == [true, true])
            #expect(filled("capsule") == [true, false])
            #expect(filled("plain") == [false, false])
        }
    }

    @Test("Keys go down, repeat and come up")
    func liveKeyPhases() async throws {
        @MainActor final class Log { var lines: [String] = [] }
        let log = Log(), backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Text(verbatim: "keys").onKeyPress(phases: .all) { press in
            log.lines.append("\(press.key == .home ? "home" : press.characters) \(press.phase == .down ? "down" : press.phase == .up ? "up" : "repeats")")
            return .handled
        })
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 200, height: 100) {
            guard let view = backend.liveWidgets.first(where: { $0.value.properties.gestureKind == "keyPress" })?.key else { Issue.record("no view"); return }
            for isDown in [true, true, false] { backend.emitWindowKey(0x61, isDown: isDown, in: view) }
            // Shift types nothing.
            for isDown in [true, false] { backend.emitWindowKey(0xFFE1, isDown: isDown, in: view) }
            for isDown in [true, false] { backend.emitWindowKey(0xFF50, isDown: isDown, in: view) }
            #expect(log.lines == ["a down", "a repeats", "a up", "home down", "home up"])
        }
    }

    @Test("A font of 40 units is as high in a text, a part of one, an editor and a canvas")
    func liveFontSizes() async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        var part = AttributedString("Size")
        part.font = TepCore.Font.system(size: 40)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            Text(verbatim: "Size").font(.system(size: 40))
            Text(part)
            Text(verbatim: "Size").font(.system(size: 20))
        })
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 300, height: 300) {
            let heights = backend.liveWidgets.filter { $0.value.kind == .text }.keys.sorted { $0.rawValue < $1.rawValue }.map { backend.liveSize(of: $0).height }
            guard heights.count == 3 else { Issue.record("\(heights)"); return }
            let canvas = backend.layout(CanvasText(runs: [.init(text: "Size", size: 40, weight: 400, color: Color.primary.value)]))?.height ?? 0
            #expect(abs(heights[0] - canvas) <= 2 && abs(heights[1] - canvas) <= 2, "\(heights), \(canvas)")
            #expect(abs(heights[2] - canvas / 2) <= 2, "\(heights), \(canvas)")
            #expect(backend.shownSize(of: .system(size: 40)) == 40)
        }
    }

    @Test("Suggestions are over the page, and the field keeps the focus")
    func liveTextSuggestions() async throws {
        struct Page: View {
            @State private var text = ""
            @FocusState private var isUsed: Bool
            var body: some View {
                VStack {
                    Button("Use") { isUsed = true } // the first one gets the focus of a new window
                    TextField("fruit", text: $text).focused($isUsed)
                        .textInputSuggestions(["apple", "pear"], id: \.self) { Text(verbatim: "try " + $0).textInputCompletion($0) }
                    Text(verbatim: "below").named("below")
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Page())
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 300, height: 300) {
            @MainActor func one(_ matches: (WidgetDescriptor) -> Bool) -> WidgetHandle? { backend.liveWidgets.first { matches($0.value) }?.key }
            guard let field = one({ $0.kind == .textField }), let below = one({ $0.properties.text == "below" }), let popover = one({ $0.kind == .popover }),
                  let use = one({ $0.properties.title == "Use" }) else { Issue.record("incomplete"); return }
            let place = backend.livePlace(of: below)
            #expect(!(backend.livePopoverIsVisible(for: popover) == true))
            backend.emitNativeClick(for: use)
            for _ in 0..<200 where !(backend.livePopoverIsVisible(for: popover) == true) {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            #expect((backend.livePopoverIsVisible(for: popover) == true))
            #expect(one { $0.properties.text == "try pear" } != nil)
            GTK4MainQueueBridge.iteratePendingMainLoopEvents()
            #expect(backend.liveHasFocus(field))
            #expect(backend.livePlace(of: below) == place)
        }
    }

    @Test("Arrow keys go from a field into its suggestions and back")
    func liveSuggestionKeys() async throws {
        @MainActor final class Told { var focus: [Bool] = [] }
        struct Page: View {
            let told: Told
            @State private var text = ""
            @FocusState private var isUsed: Bool
            var body: some View {
                VStack {
                    Button("Use") { isUsed = true }
                    TextField("fruit", text: $text).focused($isUsed).onChange(of: isUsed) { told.focus.append(isUsed) }
                        .textInputSuggestions(["apple", "apricot", "pear"].filter { text.isEmpty || $0.hasPrefix(text) && $0 != text }, id: \.self) {
                            Text(verbatim: "try " + $0).textInputCompletion($0)
                        }
                    Text(verbatim: "fruit \(text)")
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true), told = Told()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Page(told: told))
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 300, height: 300) {
            @MainActor func one(_ matches: (WidgetDescriptor) -> Bool) -> WidgetHandle? { backend.liveWidgets.first { matches($0.value) }?.key }
            guard let field = one({ $0.kind == .textField }), let popover = one({ $0.kind == .popover }), let use = one({ $0.properties.title == "Use" })
            else { Issue.record("incomplete"); return }
            @MainActor func wait(_ milliseconds: Int, until isSo: () -> Bool = { false }) async {
                for _ in 0..<(milliseconds / 10) where !isSo() {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(10))
                }
            }
            /// The suggestion with the focus, or "field".
            @MainActor func focused() -> String {
                if backend.liveHasFocus(field) { return "field" }
                let buttons = backend.liveWidgets.filter { $0.value.kind == .button && backend.liveHasFocus($0.key) }
                return buttons.first.map { button in
                    ["apple", "apricot", "pear"].first { name in one { $0.properties.text == "try " + name }.map { backend.isLive($0, in: button.key) } == true } ?? "a button"
                } ?? "nothing"
            }
            @MainActor func isOpen() -> Bool { backend.livePopoverIsVisible(for: popover) == true }
            @MainActor func press(_ key: Int32, _ expected: String, line: Int = #line) async {
                #expect(backend.pressLiveSuggestionKey(key, for: popover), "line \(line)")
                await wait(500) // longer than they stay without the focus
                #expect(focused() == expected, "line \(line)")
            }
            backend.emitNativeClick(for: use)
            await wait(3000, until: isOpen)
            await wait(100)
            await press(GDK_KEY_Down, "apple")
            await press(GDK_KEY_Down, "apricot")
            #expect(isOpen())
            await press(GDK_KEY_Up, "apple")
            await press(GDK_KEY_Up, "field")
            await press(GDK_KEY_Down, "apple")
            #expect(told.focus == [true], "for the app the field has it all the time")
            // Choosing one leaves the person in the field, without suggestions.
            if let button = backend.liveWidgets.first(where: { $0.value.kind == .button && backend.liveHasFocus($0.key) })?.key { backend.emitNativeClick(for: button) }
            await wait(600)
            let filled = one { $0.properties.text == "fruit apple" } != nil
            #expect(filled && focused() == "field" && !isOpen(), "\(filled) \(focused()) \(isOpen()) \(told.focus)")
            #expect(backend.liveTextSelection(of: field) == 5..<5, "the person types on after it")
            backend.emitNativeTextEdit(for: field, text: "ap")
            await wait(3000, until: isOpen)
            await press(GDK_KEY_Down, "apple")
            await press(GDK_KEY_Escape, "field")
            #expect(!isOpen())
            backend.emitNativeTextEdit(for: field, text: "a")
            await wait(3000, until: isOpen)
            await press(GDK_KEY_Escape, "field")
            #expect(!isOpen())
            #expect(told.focus == [true])
            // From the suggestions to something else: then the field has lost it.
            backend.emitNativeTextEdit(for: field, text: "ap")
            await wait(3000, until: isOpen)
            await press(GDK_KEY_Down, "apple")
            backend.focusLive(use)
            await wait(700)
            #expect(told.focus == [true, false] && !isOpen())
        }
    }

    @Test("A button in a popover does its work and leaves it open")
    func liveButtonsInPopovers() async throws {
        struct Page: View {
            @State private var isShown = true
            @State private var count = 0
            var body: some View {
                Text(verbatim: "count \(count)").popover(isPresented: $isShown) {
                    VStack {
                        Button("More") { count += 1 }
                        Button("Done") { isShown = false }
                    }
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Page())
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 300, height: 300) {
            @MainActor func one(_ matches: (WidgetDescriptor) -> Bool) -> WidgetHandle? { backend.liveWidgets.first { matches($0.value) }?.key }
            @MainActor func click(_ title: String) async {
                guard let button = one({ $0.properties.title == title }) else { Issue.record("no \(title)"); return }
                backend.emitNativeClick(for: button)
                for _ in 0..<20 {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(10))
                }
            }
            guard let popover = one({ $0.kind == .popover }) else { Issue.record("no popover"); return }
            await click("More")
            await click("More")
            #expect(one { $0.properties.text == "count 2" } != nil && backend.livePopoverIsVisible(for: popover) == true)
            await click("Done")
            #expect(backend.livePopoverIsVisible(for: popover) != true)
        }
    }

    @Test("Images are copied to other programs and pasted from them")
    func liveClipboardImages() async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let clipboard = GTK4Clipboard(), png = FocusAndCommandsTests.png
        clipboard.setImage(png, text: "ours")
        #expect(clipboard.getImage() == png && clipboard.getString() == "ours")
        // Clipboard managers are told of a secret.
        for isSecret in [true, false] {
            clipboard.set("pin", isSecret: isSecret)
            let formats = gdk_clipboard_get_formats(gdk_display_get_clipboard(gdk_display_get_default()))
            #expect((gdk_content_formats_contain_mime_type(formats, "x-kde-passwordManagerHint") != 0) == isSecret)
        }
        // The same as another program offers it: GTK reads it through a pipe.
        for text in ["theirs", nil] {
            clipboard.setString("before")
            #expect(clipboard.getImage() == nil)
            GTK4Clipboard.offer(png, text: text, isOurs: false)
            for _ in 0..<200 where clipboard.getImage() == nil {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try await Task.sleep(for: .milliseconds(17))
            }
            #expect(clipboard.getImage() == png)
            #expect(clipboard.getString() == text)
        }
    }
}
#endif
