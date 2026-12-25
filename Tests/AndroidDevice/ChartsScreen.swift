import Charts
import SwiftUI

struct ChartsScreen: View {
    private struct Day: Identifiable {
        let id: Int
        let kind: String
        let count: Double
        var date: Date { Calendar.current.date(from: DateComponents(year: 2025, month: 1, day: 1 + id))! }
    }

    private let days = (0..<8).flatMap { day in
        [Day(id: day, kind: "Walks", count: Double(3 + day * 7 % 5)), Day(id: day, kind: "Rides", count: Double(1 + day * 3 % 4))]
    }
    private let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
    @State private var picked = "nothing"

    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: "picked \(picked)")
            HStack {
                Chart {
                    BarMark(x: .value("Place", "A"), y: .value("Count", 10)).foregroundStyle(red)
                    BarMark(x: .value("Place", "A"), y: .value("Count", 10)).foregroundStyle(blue)
                    BarMark(x: .value("Place", "B"), y: .value("Count", 20)).foregroundStyle(red)
                }
                .chartXAxis(.hidden).chartYAxis(.hidden).named("stacked")
                Chart {
                    BarMark(x: .value("Count", 10), y: .value("Place", "Top")).foregroundStyle(red)
                    BarMark(x: .value("Count", 5), y: .value("Place", "Bottom")).foregroundStyle(blue)
                }
                .chartXAxis(.hidden).chartYAxis(.hidden).named("lying")
            }
            .frame(height: 110)
            Chart {
                BarMark(x: .value("Fruit", "Apple"), y: .value("Count", 40)).annotation { Text(verbatim: "forty").font(.caption).bold() }
                BarMark(x: .value("Fruit", "Pear"), y: .value("Count", 25)).annotation(position: .overlay) { Text(verbatim: "25").foregroundStyle(.white) }
                RuleMark(y: .value("Goal", 30)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(red)
                    .annotation(position: .topTrailing) { Text(verbatim: "Goal").foregroundStyle(.red) }
            }
            .chartYAxis {
                AxisMarks(position: .trailing, values: [0, 20, 40]) { value in
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel { if let count = value.as(Int.self) { Text(verbatim: "\(count) pcs") } }
                }
            }
            .chartOverlay { proxy in
                GeometryReader { geometry in
                    Rectangle().fill(.clear).contentShape(Rectangle())
                        .onTapGesture { place in
                            let origin = geometry[proxy.plotAreaFrame].origin
                            picked = proxy.value(atX: place.x - origin.x, as: String.self) ?? "nothing"
                        }
                }
            }
            .frame(height: 150).named("fruits")
            Chart(days, id: \.count) { day in
                BarMark(x: .value("Day", day.date, unit: .day), y: .value("Count", day.count))
                    .foregroundStyle(by: .value("Kind", day.kind))
            }
            .chartForegroundStyleScale(["Walks": Color.green, "Rides": Color.orange])
            .chartXAxis { AxisMarks(values: .stride(by: .day, count: 2)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.day().month(.abbreviated)) } }
            .frame(height: 150)
            Chart {
                ForEach(days) { day in
                    LineMark(x: .value("Day", day.date), y: .value("Count", day.count))
                        .foregroundStyle(by: .value("Kind", day.kind)).symbol(by: .value("Kind", day.kind))
                        .interpolationMethod(.monotone)
                }
            }
            .chartYAxisLabel("Per day")
            .frame(height: 150)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.white)
    }
}

private extension View {
    func named(_ name: String) -> some View { accessibilityElement(children: .contain).accessibilityLabel(name) }
}

/// A chart that scrolls, and one in which values are picked.
struct ChartTouchScreen: View {
    private let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
    @State private var place = 20.0
    @State private var value: Int?
    @State private var last = "nothing"
    @State private var range: ClosedRange<Int>?

    var body: some View {
        VStack(spacing: 12) {
            Text(verbatim: "place \(Int(place.rounded()))")
            Chart(0..<40, id: \.self) { index in
                BarMark(x: .value("x", Double(index) + 0.5), y: .value("y", 10.0), width: .ratio(1))
                    .foregroundStyle(index / 5 % 2 == 0 ? red : blue).cornerRadius(0)
            }
            .chartXAxis(.hidden).chartYAxis(.hidden).chartXScale(domain: 0.0...40.0)
            .chartScrollableAxes(.horizontal).chartXVisibleDomain(length: 10.0).chartScrollPosition(x: $place)
            .chartScrollTargetBehavior(.valueAligned(unit: 5.0))
            .frame(height: 130).named("scrolling")
            Button("Go to 5") { place = 5 }
            Text(verbatim: "value \(last)")
            Text(verbatim: "range \(range.map { "\($0.lowerBound) to \($0.upperBound)" } ?? "nothing")")
            chart.chartXSelection(value: $value).frame(height: 130).named("values")
            chart.chartXSelection(range: $range).frame(height: 130).named("ranges")
            Chart { AreaPlot(x: "x", y: "y") { x in x < 0 ? 1 : 10 }.foregroundStyle(red) }
                .chartXAxis(.hidden).chartYAxis(.hidden).frame(height: 100).named("function")
        }
        .onChange(of: value) { _, new in last = new.map { "\($0)" } ?? "\(last) and gone" }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.white)
    }

    private var chart: some View {
        Chart(0..<11, id: \.self) { LineMark(x: .value("x", $0), y: .value("y", $0)) }.chartXAxis(.hidden).chartYAxis(.hidden)
    }
}

struct SlidersScreen: View {
    @State private var stepped = 0.0
    @State private var level = 8.0
    @State private var count = 0
    @State private var events = ""

    var body: some View {
        VStack(spacing: 16) {
            Text(verbatim: "steps \(stepped) \(events)")
            Slider(value: $stepped, in: 0...1, step: 0.25) { events += $0 ? "begin " : "end " }.accessibilityLabel("steps")
            Slider(value: $level, in: 0...10, neutralValue: 5, enabledBounds: 2...9) { Text("Level") }
                minimumValueLabel: { Text("lo") } maximumValueLabel: { Text("hi") } ticks: { SliderTick("Five", 5) }
            Slider(value: $level, in: 0...10, neutralValue: 5, enabledBounds: 2...9) { Text("Bare") }
                .sliderThumbVisibility(.hidden).tint(Color(red: 1, green: 0, blue: 0)).background(Color.white).named("neutral")
            Text(verbatim: "level \(Int(level.rounded()))")
            Button("More") { count += 1 }.buttonStyle(.bordered).buttonRepeatBehavior(.enabled)
            Text(verbatim: "count \(count)")
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.white)
    }
}

private struct DraggedCard: Codable, Identifiable, Transferable {
    var id: Int
    static var transferRepresentation: some TransferRepresentation { CodableRepresentation(contentType: .json) }
}

struct DragItemsScreen: View {
    @State private var got = "nothing"
    @State private var drag = "none"
    @State private var drop = "none"
    @State private var refused = 0

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                ForEach(1..<4) { Text("card \($0)").frame(width: 90, height: 60).draggable(containerItemID: $0) }
            }
            .dragContainer(for: DraggedCard.self) { (ids: [Int]) in ids.filter { $0 != 2 }.map { DraggedCard(id: $0) } }
            .dragContainerSelection([1, 3])
            .onDragSessionUpdated { drag = "\($0.phase)" }
            Text("drop here").frame(width: 300, height: 90)
                .dropDestination(for: DraggedCard.self) { items, _ in got = items.map { "\($0.id)" }.joined(separator: " and ") }
                .onDropSessionUpdated { if $0.phase == .active { drop = $0.location.y > 0 && $0.location.y < 90 ? "inside" : "outside" } }
            Text("not here").frame(width: 300, height: 90)
                .dropDestination(for: DraggedCard.self) { _, _ in refused += 1 }
                .dropConfiguration { _ in DropConfiguration(operation: .forbidden) }
            Text(verbatim: "got \(got)")
            Text(verbatim: "drag \(drag.contains("cancel") ? "cancelled" : drag)")
            Text(verbatim: "over \(drop)")
            Text(verbatim: "refused \(refused)")
        }
    }
}

struct ReorderScreen: View {
    private struct Letter: Identifiable { var id: String }
    @State private var rows = ["Ape", "Bee", "Cat"].map(Letter.init(id:))
    @State private var cells = ["One", "Two", "Three", "Four"].map(Letter.init(id:))
    @State private var selection: String?

    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: "rows \(rows.map(\.id).joined(separator: " "))")
            Text(verbatim: "cells \(cells.map(\.id).joined(separator: " "))")
            Text(verbatim: "chosen \(selection ?? "none")")
            List(selection: $selection) {
                ForEach(rows) { Text($0.id) }.onMove { rows.move(fromOffsets: $0, toOffset: $1) }
            }
            .frame(height: 260)
            LazyVGrid(columns: [GridItem(), GridItem()]) {
                ForEach(cells) { Text($0.id).frame(maxWidth: .infinity, minHeight: 70) }.reorderable()
            }
            .reorderContainer(for: Letter.self) { difference in
                let moving = cells.filter { difference.sources.contains($0.id) }
                cells.removeAll { difference.sources.contains($0.id) }
                var place = cells.endIndex
                if case .before(let id) = difference.destination.position { place = cells.firstIndex { $0.id == id } ?? place }
                cells.insert(contentsOf: moving, at: place)
            }
        }
        .padding()
    }
}

/// The cases of docs/conformance/layout.md that are about frames, fixed sizes and overlays.
struct LayoutCasesScreen: View {
    @State private var measured = CGSize.zero
    private let red = Color(red: 1, green: 0, blue: 0), green = Color(red: 0, green: 1, blue: 0), blue = Color(red: 0, green: 0, blue: 1)

    var body: some View {
        VStack(spacing: 4) {
            Text("layout cases")
            red.frame(width: 40, height: 10).background(alignment: .topLeading) {
                green.frame(width: 80, height: 10).onGeometryChange(for: CGSize.self, of: { $0.size }) { measured = $0 }
            }
            Text(verbatim: "measured \(Int(measured.width)) by \(Int(measured.height))")
            VStack(spacing: 0) { red }.padding(.leading, 30).frame(width: 150, height: 40).background(blue.accessibilityLabel("padding"))
            VStack(alignment: .leading, spacing: 0) { red.frame(width: 40, height: 20); green.frame(width: 80, height: 20) }
                .frame(width: 200, height: 40).background(blue.accessibilityLabel("stack"))
            HStack(spacing: 0) {
                Text("Several long words that give way").background(red)
                Text("These stay whole").fixedSize(horizontal: true, vertical: false).background(green)
            }
            .frame(width: 180).background(blue.accessibilityLabel("fixed"))
            red.aspectRatio(1, contentMode: .fit).overlay(alignment: .leading) { GeometryReader { _ in green }.frame(width: 10) }
                .frame(width: 80, height: 160).background(blue.accessibilityLabel("meter"))
            red.frame(width: 40, height: 20).overlay { green.frame(width: 60, height: 60) }
                .frame(width: 100, height: 100).background(blue.accessibilityLabel("larger"))
            red.frame(width: 80, height: 60).overlay { Text("Several words here") }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.white)
    }
}

struct AnchorsScreen: View {
    @State private var count = 2
    @State private var isLong = false

    var body: some View {
        VStack {
            HStack {
                Button("Add lines") { count += 60 }
                Button("Another") { isLong = true }
            }
            Group {
                if isLong {
                    ScrollView { VStack { ForEach(0..<count, id: \.self) { Text(verbatim: "other \($0)") } } }
                } else {
                    ScrollView { VStack { ForEach(0..<count, id: \.self) { Text(verbatim: "line \($0)") } } }
                        .defaultScrollAnchor(.bottom, for: .alignment)
                }
            }
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
        }
    }
}

private enum Mark: AlignmentID { static func defaultValue(in context: ViewDimensions) -> CGFloat { context.width * 0.75 } }
private enum Middle: AlignmentID { static func defaultValue(in context: ViewDimensions) -> CGFloat { context.height * 0.5 } }
private extension HorizontalAlignment { static let mark = HorizontalAlignment(Mark.self) }
private extension Alignment { static let marks = Alignment(horizontal: .mark, vertical: VerticalAlignment(Middle.self)) }

struct AlignmentCasesScreen: View {
    private let red = Color(red: 1, green: 0, blue: 0), green = Color(red: 0, green: 1, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
    var body: some View {
        VStack(spacing: 40) {
            Text("alignment cases")
            red.frame(width: 40, height: 40).frame(width: 200, height: 60, alignment: .marks).background(blue.accessibilityLabel("frame"))
            red.frame(width: 100, height: 60).accessibilityLabel("overlay").overlay(alignment: .marks) { green.frame(width: 20, height: 20) }
            red.frame(width: 40, height: 40).background(alignment: .marks) { green.frame(width: 80, height: 20) }
                .frame(width: 160, height: 60).background(blue.accessibilityLabel("behind"))
            AnyLayout(VStackLayout(alignment: .mark, spacing: 0)).callAsFunction {
                red.frame(width: 40, height: 30)
                green.frame(width: 80, height: 30)
            }
            .background(blue.accessibilityLabel("layout"))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).background(Color.white)
    }
}

/// Draws each character by itself, those that are marked half as strong, over a line under the text.
private struct EachCharacter: TextRenderer {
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

struct TextRendererScreen: View {
    private let red = Color(red: 1, green: 0, blue: 0), green = Color(red: 0, green: 1, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
    var body: some View {
        VStack(spacing: 30) {
            Text("text renderer")
            (Text(verbatim: "██").foregroundColor(red) + Text(verbatim: "██").foregroundColor(green)).font(.system(size: 40))
                .textRenderer(EachCharacter()).accessibilityLabel("characters").background(blue)
            (Text(verbatim: "██").foregroundColor(red) + Text(verbatim: "██").foregroundColor(red).customAttribute(EachCharacter.Faint()))
                .font(.system(size: 40)).textRenderer(EachCharacter()).accessibilityLabel("faint").background(Color.white)
            Canvas { context, size in
                let text = context.resolve(Text(verbatim: "███").font(.system(size: 30)).foregroundColor(red))
                let measured = text.measure(in: size)
                context.fill(Path(CGRect(x: 0, y: 0, width: measured.width, height: size.height)), with: .color(green))
                context.draw(text, at: CGPoint(x: 0, y: size.height / 2), anchor: .leading)
            }
            .frame(width: 200, height: 100).background(blue.accessibilityLabel("measured"))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).background(Color.white)
    }
}

struct RichTextScreen: View {
    @State private var text: AttributedString = {
        var text = AttributedString("██")
        text.foregroundColor = Color(red: 1, green: 0, blue: 0)
        text.font = .system(size: 60)
        return text
    }()
    @State private var selection = AttributedTextSelection()

    var body: some View {
        VStack(spacing: 20) {
            Text("rich text")
            Text("parts " + text.runs.map { String(text[$0.range].characters.count) }.joined(separator: " "))
            Button("Green next") {
                selection = AttributedTextSelection(insertionPoint: text.endIndex)
                text.transformAttributes(in: &selection) { $0.foregroundColor = Color(red: 0, green: 1, blue: 0) }
            }
            Button("Green last") {
                var last = AttributedTextSelection(range: text.characters.index(before: text.endIndex)..<text.endIndex)
                text.transformAttributes(in: &last) { $0.foregroundColor = Color(red: 0, green: 1, blue: 0) }
            }
            TextEditor(text: $text, selection: $selection).textEditorStyle(.plain).frame(width: 300, height: 120)
                .background(Color.white.accessibilityLabel("editor"))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).background(Color.white)
    }
}

struct FindingScreen: View {
    @State private var text = "One pear\nand two pears\nand a plum"
    @State private var isFinding = false

    var body: some View {
        VStack(spacing: 12) {
            Text("finding")
            Button("Find in text") { isFinding = true }
            TextEditor(text: $text).textEditorStyle(.plain).findNavigator(isPresented: $isFinding)
            Text("text " + text.replacingOccurrences(of: "\n", with: "/"))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).background(Color.white)
    }
}

/// An image goes to the system's clipboard and comes back from there.
struct ClipboardImagesScreen: View {
    @State private var found = "nothing"
    @State private var pasted: Image?
    @State private var field = "typed"

    var body: some View {
        VStack(spacing: 12) {
            Text("clipboard images")
            Text("found \(found)")
            Button("Copy image") {
                UIPasteboard.general.image = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAgAAAAECAIAAAA8r+mnAAAAEklEQVR4nGP4z8CAFWEXJUsCAFpeH+EeQoQoAAAAAElFTkSuQmCC").flatMap { UIImage(data: $0) }
            }
            Button("Copy text") { UIPasteboard.general.string = "words" }
            Button("Copy secret") {
                UIPasteboard.general.setItems([["public.plain-text": "secret"]], options: [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(8)])
            }
            Button("Look") {
                let clipboard = UIPasteboard.general
                let size = clipboard.image.map { "\(Int($0.size.width)) by \(Int($0.size.height))" }
                found = "\(size ?? "no image"), \(clipboard.hasImages), \(clipboard.string ?? "no text")"
            }
            PasteButton(payloadType: Image.self) { pasted = $0.first }
            TextField("field", text: $field)
            if let pasted {
                pasted.resizable().frame(width: 80, height: 40).accessibilityLabel("pasted image")
            }
        }
    }
}

struct KeysScreen: View {
    @FocusState private var isFocused: Bool
    @State private var presses: [String] = []
    @State private var held: [String] = []

    var body: some View {
        VStack(spacing: 20) {
            Text("keys")
            Text("pressed " + presses.joined(separator: " "))
            Text("held " + held.joined(separator: " "))
            Text("take keys").padding(20).focused($isFocused)
                .onKeyPress(phases: .all) { press in
                    presses.append("\(press.characters)-\(press.phase == .down ? "down" : press.phase == .up ? "up" : "repeats")")
                    return .handled
                }
            Button("Focus") { isFocused = true }
        }
        .onModifierKeysChanged(initial: false) { _, new in held.append(new == .shift ? "shift" : new.isEmpty ? "none" : "other") }
    }
}
