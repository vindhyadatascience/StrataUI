import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore

private struct Loud: TextAttribute { var level = 1 }

/// Notes what it is asked to draw, and draws it.
private struct NotingRenderer: TextRenderer {
    final class Notes { var layouts: [Text.Layout] = []; var amounts: [Double] = [] }
    let notes: Notes
    var amount = 0.0
    var padding = EdgeInsets()

    var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }
    var displayPadding: EdgeInsets { padding }

    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        notes.layouts.append(layout)
        notes.amounts.append(amount)
        for line in layout {
            for run in line {
                guard run[Loud.self] != nil else { ctx.draw(run); continue }
                for slice in run {
                    var copy = ctx
                    copy.opacity = 0.5
                    copy.translateBy(x: 0, y: 3)
                    copy.draw(slice)
                }
            }
        }
    }
}

@MainActor
@Suite("Text drawn by the app")
struct TextRendererTests {
    private func canvases(_ reconciler: Reconciler) -> [WidgetDescriptor] {
        (reconciler.backend as? MockBackend)?.findWidgets { $0.descriptor.kind == .canvas }.map(\.descriptor) ?? []
    }

    private func texts(_ commands: [CanvasDrawCommand]) -> [String] {
        commands.compactMap {
            switch $0 {
            case .drawText(let text, _, _, _, _, _): text
            case .styledText(let text, _, _): text.string
            default: nil
            }
        }
    }

    @Test("A canvas measures its texts, breaks them into lines and cuts them off")
    func measuring() throws {
        let context = GraphicsContext()
        let text = context.resolve(Text(verbatim: "one two three").font(.system(size: 14)))
        #expect(text.measure(in: CGSize(width: 1000, height: 1000)) == CGSize(width: 104, height: 18))
        let two = text.measure(in: CGSize(width: 60, height: 1000))
        #expect(two == CGSize(width: 56, height: 36))
        #expect(text.measure(in: CGSize(width: 60, height: 20)).height == 18)
        #expect(text.lastBaseline(in: CGSize(width: 60, height: 100)) - text.firstBaseline(in: CGSize(width: 60, height: 100)) == 18)
        let large = context.resolve(Text(verbatim: "one two three").font(.system(size: 28)))
        #expect(large.measure(in: CGSize(width: 1000, height: 1000)) == CGSize(width: 208, height: 36))
    }

    #if !os(Windows)
    @Test("A canvas draws a text with several styles, and the color it is resolved in")
    func styles() throws {
        let context = GraphicsContext()
        context.draw(Text(verbatim: "a ") + Text(verbatim: "b").italic().foregroundColor(.red), at: CGPoint(x: 5, y: 6))
        guard case .styledText(let text, let at, let anchor)? = context.commands.last else { Issue.record("no styled text"); return }
        #expect(text.runs.map(\.text) == ["a ", "b"])
        #expect(text.runs.map(\.isItalic) == [nil, true])
        #expect(text.runs[1].color == Color.red.value)
        #expect((at.x, at.y, anchor.x, anchor.y) == (5, 6, 0.5, 0.5))
        var resolved = context.resolve(Text(verbatim: "label"))
        resolved.shading = .color(.green)
        context.draw(resolved, at: .zero)
        guard case .drawText("label", _, let color, 14, _, nil)? = context.commands.last else { Issue.record("no label"); return }
        #expect(color == Color.green.value)
        context.draw(Text(verbatim: "one two three"), in: CGRect(x: 1, y: 2, width: 60, height: 100))
        guard case .styledText(let broken, _, _)? = context.commands.last else { Issue.record("no lines"); return }
        #expect(broken.width == 60)
    }
    #endif

    @Test("A renderer gets lines, runs and characters with their attributes, and the host shows what it draws")
    func layout() throws {
        let notes = NotingRenderer.Notes()
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            (Text(verbatim: "Say ") + Text(verbatim: "hey").customAttribute(Loud(level: 2)))
                .font(.system(size: 14))
                .textRenderer(NotingRenderer(notes: notes))
        )
        for widget in backend.findWidgets(where: { $0.descriptor.kind == .group }) { backend.layOut(widget.handle, size: CGSize(width: 56, height: 18)) }
        reconciler.flushIfNeeded()
        let layout = try #require(notes.layouts.last), line = try #require(layout.first)
        #expect(layout.count == 1)
        #expect(line.count == 2)
        #expect(line[0][Loud.self] == nil)
        #expect(line[1][Loud.self]?.level == 2)
        #expect(line[1].count == 3)
        #expect(line[1][0].typographicBounds.rect.minX == 32)
        #expect(line[1][2].typographicBounds.width == 8)
        #expect(line[1].characterIndices.map(\.value) == [4, 5, 6])
        #expect(line.typographicBounds.width == 56)
        #expect(line[0].layoutDirection == .leftToRight)
        let canvas = try #require(canvases(reconciler).last), commands = canvas.properties.canvasCommands ?? []
        #expect(texts(commands) == ["Say ", "h", "e", "y"])
        #expect(canvas.properties.accessibilityLabel == "Say hey")
        let unseen = try #require(backend.findFirst(kind: .text)).descriptor
        #expect(unseen.properties.text == "Say hey")
        #expect(unseen.properties.opacity == 0)
    }

    @Test("A renderer has the style and the limits set around it, and room to draw outside")
    func surroundings() throws {
        let notes = NotingRenderer.Notes()
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            VStack {
                Text(verbatim: "one two three")
                    .textRenderer(NotingRenderer(notes: notes, padding: EdgeInsets(top: 4, leading: 5, bottom: 6, trailing: 7)))
            }
            .font(.system(size: 28)).lineLimit(1).foregroundStyle(.red)
        )
        for widget in backend.findWidgets(where: { $0.descriptor.kind == .group }) { backend.layOut(widget.handle, size: CGSize(width: 120, height: 36)) }
        reconciler.flushIfNeeded()
        let layout = try #require(notes.layouts.last)
        #expect(layout.count == 1)
        #expect(layout.isTruncated)
        #expect(layout[0][0].style.size == 28)
        #expect(layout[0][0].style.color == Color.red.value)
        let canvas = try #require(canvases(reconciler).last)
        #expect(canvas.properties.frame?.width == 132)
        #expect(canvas.properties.frame?.height == 46)
    }

    @Test("A renderer is animated by its animatable data")
    func animation() throws {
        struct Growing: View {
            let notes: NotingRenderer.Notes
            @State private var amount = 0.0
            var body: some View {
                VStack {
                    Text(verbatim: "hey").textRenderer(NotingRenderer(notes: notes, amount: amount))
                    Button("Grow") { withAnimation(.linear(duration: 1)) { amount = 1 } }
                }
            }
        }
        let notes = NotingRenderer.Notes()
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        var now = 100.0
        reconciler.animator.clock = { now }
        reconciler.animator.isAutomatic = false
        reconciler.mount(Growing(notes: notes))
        backend.tap(try #require(backend.findFirst(kind: .button)).handle)
        reconciler.flushIfNeeded()
        for step in [0.25, 0.5, 1.5] {
            now = 100 + step
            reconciler.animator.showFrame()
            reconciler.flushIfNeeded()
            notes.amounts.append(-1)
        }
        let shown = notes.amounts.split(separator: -1).compactMap(\.last)
        #expect(shown.count == 3)
        #expect(zip(shown, [0.25, 0.5, 1]).allSatisfy { abs($0 - $1) < 0.01 }, "\(notes.amounts)")
    }

    @Test("Android: the places of the characters are those that the host answers, counted in UTF-16")
    func android() throws {
        let registry = TepAndroidSessionRegistry.shared
        registry.textMeasurer = { text in
            // "é👋x": the emoji has two units.
            guard let text, String(cString: text).contains("👋") else { return nil }
            return strdup(#"{"width":30,"height":20,"isTruncated":false,"lines":[{"start":0,"end":4,"x":1,"baseline":15,"width":30,"ascent":15,"descent":5,"edges":[1,8,8,21,31]}]}"#)
        }
        defer { registry.textMeasurer = nil }
        let layout = try #require(ComposeBackend().layout(CanvasText(runs: [.init(text: "é👋x", size: 14)])))
        #expect(layout.lines.map(\.characters) == [0..<3])
        #expect(layout.lines[0].edges == [1, 8, 21, 31])
        #expect(ComposeBackend().layout(CanvasText(runs: [.init(text: "other", size: 14)])) == nil)
    }
}
