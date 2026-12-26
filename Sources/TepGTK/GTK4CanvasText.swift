#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import TepCore

func pangoStretch(_ width: Font.Width) -> String { GTK4StyleRenderer.stretch(width).replacingOccurrences(of: "-", with: "") }

/// Measures and draws the texts of canvases with Pango.
enum GTK4CanvasText {
    /// The text with its styles. Without colors it is as large.
    static func markup(_ text: CanvasText, color: ((ColorValue) -> (Double, Double, Double, Double))? = nil) -> String {
        text.runs.map { run in
            func units(_ value: Double) -> Int { Int((value * 1024).rounded()) }
            // Pango has points here, 72 to an inch, and a label's context 96 dots to an inch unless told otherwise.
            var attributes = ["size='\(units(run.size * 72 / tepui_canvas_text_resolution()))'", "weight='\(run.weight)'"]
            if run.isItalic == true { attributes.append("style='italic'") }
            if run.isMonospaced == true { attributes.append("face='monospace'") }
            if run.isSerif == true { attributes.append("face='serif'") }
            if let width = run.fontWidth { attributes.append("stretch='\(pangoStretch(Font.Width(width)))'") }
            if run.isUnderlined == true { attributes.append("underline='single'") }
            if run.isStruckThrough == true { attributes.append("strikethrough='true'") }
            if let tracking = run.tracking { attributes.append("letter_spacing='\(units(tracking))'") }
            if let offset = run.baselineOffset { attributes.append("rise='\(units(offset))'") }
            for (value, name) in [(run.color, "fg"), (run.background ?? run.color, "bg")] {
                guard let color, name == "fg" || run.background != nil else { continue }
                let (r, g, b, a) = color(value)
                let hex = [r, g, b].map { String(format: "%02x", Int((min(max($0, 0), 1) * 255).rounded())) }.joined()
                attributes.append("\(name)color='#\(hex)'")
                if a < 0.999 { attributes.append("\(name)alpha='\(max(1, Int((max(a, 0) * 65535).rounded())))'") }
            }
            return "<span \(attributes.joined(separator: " "))>\(GTK4AdwaitaBackend.escapedForMarkup(run.text))</span>"
        }.joined()
    }

    private final class Reading {
        var lines: [(start: Int, length: Int, x: Double, baseline: Double, width: Double, ascent: Double, descent: Double)] = []
        var edges: [Int: Double] = [:]
    }

    static func layout(_ text: CanvasText) -> CanvasTextLayout {
        let reading = Reading()
        var width = 0.0, height = 0.0, isTruncated: Int32 = 0
        tepui_canvas_text_measure(
            markup(text), text.width ?? -1, Int32(text.lineLimit ?? 0), Int32(text.alignment ?? 0), &width, &height, &isTruncated,
            { context, start, length, x, baseline, width, ascent, descent in
                Unmanaged<Reading>.fromOpaque(context!).takeUnretainedValue().lines
                    .append((Int(start), Int(length), x, baseline, width, ascent, descent))
            },
            { context, index, x in
                let reading = Unmanaged<Reading>.fromOpaque(context!).takeUnretainedValue()
                // The end of a line can be the start of the next one, which keeps its own.
                reading.edges[(reading.lines.count - 1) << 32 | Int(index)] = x
            },
            Unmanaged.passUnretained(reading).toOpaque())
        // Pango counts in bytes.
        var starts: [Int] = [], byte = 0
        for character in text.string {
            starts.append(byte)
            byte += character.utf8.count
        }
        starts.append(byte)
        return CanvasTextLayout(width: width, height: height, lines: reading.lines.enumerated().map { number, line in
            let first = starts.firstIndex { $0 >= line.start } ?? starts.count - 1
            let end = starts.lastIndex { $0 <= line.start + line.length } ?? first
            return .init(
                characters: first..<max(first, end), x: line.x, baseline: line.baseline, width: line.width, ascent: line.ascent,
                descent: line.descent, edges: (first...max(first, end)).map { reading.edges[number << 32 | starts[$0]] ?? line.x })
        }, isTruncated: isTruncated != 0)
    }
}

extension GTK4AdwaitaBackend {
    public func layout(_ text: CanvasText) -> CanvasTextLayout? { isLiveDisplayActive ? GTK4CanvasText.layout(text) : nil }

    /// More than its own size where the desktop is set to large text. The text styles are about the desktop's.
    public func shownSize(of font: Font) -> Double {
        font.pointSize * textZoomScale * (font.style == nil && isLiveDisplayActive ? tepui_canvas_text_resolution() / 96 : 1)
    }

    func draw(_ text: CanvasText, at point: LayoutPoint, anchor: LayoutPoint, cr: OpaquePointer, widget: UnsafeMutablePointer<GtkWidget>?) {
        let markup = GTK4CanvasText.markup(text) { self.resolvedCanvasRGBA($0, widget: widget) }
        tepui_cairo_draw_canvas_text(
            cr, markup, text.width ?? -1, Int32(text.lineLimit ?? 0), Int32(text.alignment ?? 0), point.x, point.y, anchor.x, anchor.y)
    }
}
#endif
