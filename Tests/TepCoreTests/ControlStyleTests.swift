import Foundation
import Testing
@testable import TepCore

@Suite("Styles that an app writes for controls")
@MainActor
struct ControlStyleTests {
    private func mount(_ view: some View, setUp: (MockBackend) -> Void = { _ in }) -> MockBackend {
        let backend = MockBackend(autoFlush: true)
        setUp(backend)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        keep.append(reconciler)
        return backend
    }

    private let keep = Keep()

    @MainActor private final class Keep {
        var reconcilers: [Reconciler] = []
        func append(_ reconciler: Reconciler) { reconcilers.append(reconciler) }
    }

    private func texts(_ backend: MockBackend) -> [String] {
        backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text)
    }

    private func count(_ kind: WidgetKind, _ backend: MockBackend) -> Int { backend.findWidgets { $0.descriptor.kind == kind }.count }

    private struct Card: GroupBoxStyle {
        var note = "card"
        @Environment(\.isEnabled) private var isEnabled
        func makeBody(configuration: Configuration) -> some View {
            VStack { Text(verbatim: "\(note) \(isEnabled)"); configuration.label; configuration.content }
        }
    }

    @Test("A group box style reads the environment, and a named style inside it wins")
    func groupBox() {
        let backend = mount(VStack {
            GroupBox("A") { Text("a") }
            GroupBox("B") { Text("b") }.groupBoxStyle(.automatic)
        }.groupBoxStyle(Card()).disabled(true))
        #expect(texts(backend) == ["card false", "A", "a", "b"])
        #expect(count(.groupBox, backend) == 1)
    }

    private struct Changing: View {
        @TepCore.State private var taps = 0
        var body: some View {
            Button("Tap") { taps += 1 }
            Kept().groupBoxStyle(Card(note: "taps \(taps)"))
        }
        struct Kept: View { var body: some View { GroupBox("A") { Text("a") } } }
    }

    @Test("A style that changes is drawn again")
    func changes() throws {
        let backend = mount(Changing())
        #expect(texts(backend).first == "taps 0 true")
        try backend.tap(#require(backend.findFirst(kind: .button)).handle)
        #expect(texts(backend) == ["taps 1 true", "A", "a"])
    }

    private struct Folding: DisclosureGroupStyle {
        func makeBody(configuration: Configuration) -> some View {
            VStack {
                Button { configuration.isExpanded.toggle() } label: { configuration.label }
                if configuration.isExpanded { configuration.content }
            }
        }
    }

    @Test("A disclosure group style opens the group, with a binding and without")
    func disclosureGroup() throws {
        let backend = mount(VStack { DisclosureGroup("More") { Text("inside") } }.disclosureGroupStyle(Folding()))
        #expect(!texts(backend).contains("inside"))
        #expect(count(.disclosureGroup, backend) == 0)
        try backend.tap(#require(backend.findFirst(kind: .button)).handle)
        #expect(texts(backend).contains("inside"))
        try backend.tap(#require(backend.findFirst(kind: .button)).handle)
        #expect(!texts(backend).contains("inside"))
    }

    private struct Percent: GaugeStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
            Text(verbatim: "gauge \(Int(configuration.value * 100))")
            configuration.maximumValueLabel
        }
    }

    private struct Done: ProgressViewStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
            Text(verbatim: "progress \(configuration.fractionCompleted.map { Int($0 * 100) } ?? -1)")
        }
    }

    @Test("Gauge and progress styles get the part that is done")
    func gaugeAndProgress() {
        let backend = mount(VStack {
            Gauge(value: 30, in: 20...40) { Text("Heat") } currentValueLabel: { Text("30") } minimumValueLabel: { Text("20") } maximumValueLabel: { Text("40") }
            ProgressView("Load", value: 2, total: 8)
            ProgressView()
        }.gaugeStyle(Percent()).progressViewStyle(Done()))
        #expect(texts(backend) == ["Heat", "gauge 50", "40", "Load", "progress 25", "progress -1"])
    }

    @Test("A progress view's label is above a bar and below a spinner")
    func progressLabels() {
        func order(_ view: some View, titled: Bool = true) -> [String] {
            let backend = mount(view) { $0.showsProgressTitles = titled }
            return backend.findWidgets { [.text, .progress].contains($0.descriptor.kind) }
                .map { ($0.descriptor.properties.text ?? "progress") + ($0.descriptor.properties.title.map { " titled \($0)" } ?? "") }
        }
        #expect(order(ProgressView(value: 0.5) { Text("Half") }) == ["Half", "progress"])
        #expect(order(ProgressView { Text("Busy") }) == ["progress", "Busy"])
        #expect(order(ProgressView(value: 0.5) { Text("Half") } currentValueLabel: { Text("50%") }) == ["Half", "progress", "50%"])
        // A bar without a value is one for the style that the app gave the whole.
        #expect(order(ProgressView { Text("Busy") }.progressViewStyle(.linear)) == ["Busy", "progress"])
        let bar = mount(ProgressView { Text("Busy") }.progressViewStyle(.linear)).findWidgets { $0.descriptor.kind == .progress }
        #expect(bar.first?.descriptor.properties.progressViewStyleName == "linear")
        // A title is the host's, if it shows them.
        #expect(order(ProgressView("Busy")) == ["progress titled Busy"])
        #expect(order(ProgressView("Busy"), titled: false) == ["progress", "Busy"])
        #expect(order(ProgressView("Half", value: 1, total: 2), titled: false) == ["Half", "progress"])
    }

    @Test("The host's gauge has the labels of its ends and value around it, and a round one is drawn")
    func gauges() {
        let gauge = Gauge(value: 0.5) { Text("Heat") } currentValueLabel: { Text("half") }
        let linear = mount(gauge)
        #expect(texts(linear) == ["Heat", "half"])
        #expect(count(.gauge, linear) == 1)
        let round = mount(gauge.gaugeStyle(.accessoryCircularCapacity))
        #expect(texts(round) == ["half"])
        #expect(count(.gauge, round) == 0)
    }

    @Test("The tint style is the tint of where it is used")
    func tint() {
        let backend = mount(VStack {
            Circle().fill(.tint)
            Circle().stroke(.tint.opacity(0.5)).tint(.red)
            Text("a").foregroundStyle(.tint).tint(.green)
        })
        let shapes = backend.findWidgets { $0.descriptor.kind == .shape }.map(\.descriptor.properties)
        #expect(shapes[0].color == .accentColor)
        #expect(shapes[1].strokeColor?.semantic == .red && shapes[1].strokeColor?.opacity == 0.5)
        #expect(backend.findFirst(kind: .text)?.descriptor.properties.foregroundColor == .green)

        // A shape that is drawn has its colors in the commands.
        let drawn = mount(Path { $0.addRect(CGRect(x: 0, y: 0, width: 9, height: 9)) }.stroke(.tint, lineWidth: 2).tint(.red))
        let commands = drawn.findFirst(kind: .canvas)?.descriptor.properties.canvasCommands ?? []
        guard case .stroke(_, let color, _, _, _)? = commands.first else { Issue.record("nothing drawn"); return }
        #expect(color == .red)
    }

    private struct Days: DatePickerStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
            Button("Next") { configuration.selection += 86_400 }
            Text(verbatim: "day \(Int(configuration.selection.timeIntervalSince1970) / 86_400)")
        }
    }

    private struct Dated: View {
        @TepCore.State private var date = Date(timeIntervalSince1970: 0)
        var body: some View { DatePicker("When", selection: $date).datePickerStyle(Days()) }
    }

    @Test("A date picker style changes the date")
    func datePicker() throws {
        let backend = mount(Dated())
        #expect(texts(backend) == ["When", "day 0"])
        try backend.tap(#require(backend.findFirst(kind: .button)).handle)
        #expect(texts(backend) == ["When", "day 1"])
    }

    private struct Titled: MenuStyle {
        func makeBody(configuration: Configuration) -> some View { HStack { Text("menu"); Menu(configuration) } }
    }

    private struct Headed: FormStyle {
        func makeBody(configuration: Configuration) -> some View { VStack { Text("form"); configuration.content } }
    }

    @Test("Menu and form styles draw around what they get")
    func menuAndForm() {
        let backend = mount(Form { Menu("Go") { Button("Home") {} } }.formStyle(Headed()).menuStyle(Titled()))
        #expect(texts(backend).filter { $0 == "menu" || $0 == "form" } == ["form", "menu"])
        #expect(count(.menu, backend) == 1 && count(.form, backend) == 0)
    }

    private struct Underlined: TextFieldStyle {
        func _body(configuration: TextField<Self._Label>) -> some View {
            VStack { configuration.padding(4); Divider() }
        }
    }

    private struct Fields: View {
        @TepCore.State private var name = ""
        @TepCore.State private var code = ""
        @TepCore.State private var sent = 0
        @FocusState private var isFocused: Bool
        var body: some View {
            VStack {
                TextField("Name", text: $name).focused($isFocused).onSubmit { sent += 1 }.accessibilityIdentifier("name")
                SecureField("Code", text: $code)
                TextField("Plain", text: $name).textFieldStyle(.roundedBorder)
                Text(verbatim: "\(name) \(code) \(isFocused) \(sent)")
            }.textFieldStyle(Underlined())
        }
    }

    @Test("A text field style keeps the field's text, focus, submit and identifier")
    func textField() throws {
        let backend = mount(Fields())
        #expect(count(.divider, backend) == 2)
        let field = try #require(backend.findWidgets { $0.descriptor.kind == .textField && $0.descriptor.properties.accessibilityIdentifier == "name" }.first)
        #expect(backend.findWidgets { $0.descriptor.properties.accessibilityIdentifier == "name" }.count == 1)
        #expect(field.descriptor.properties.textFieldStyleName == "plain")
        backend.enterText(field.handle, text: "Ada")
        backend.enterText(try #require(backend.findFirst(kind: .secureField)).handle, text: "1234")
        backend.setFocused(field.handle, isFocused: true)
        backend.tap(field.handle)
        #expect(texts(backend).last == "Ada 1234 true 1")
        #expect(backend.findWidgets { $0.descriptor.kind == .textField }.last?.descriptor.properties.textFieldStyleName == "roundedBorder")
    }

    private struct Numbers: View {
        private static var decimal: NumberFormatter {
            let formatter = NumberFormatter()
            formatter.locale = Locale(identifier: "en_US")
            formatter.numberStyle = .decimal
            return formatter
        }

        @TepCore.State private var count = 3
        @TepCore.State private var other: NSNumber = 5
        @TepCore.State private var price = 1.5
        @TepCore.State private var whole = 2
        var body: some View {
            TextField(value: $count, format: .number) { Text("Count") }
            TextField("Other", value: $other, formatter: NumberFormatter())
            TextField("Price", value: $price, formatter: Self.decimal)
            TextField("Whole", value: $whole, formatter: NumberFormatter())
            Text(verbatim: "\(count) \(other) \(price) \(whole)")
        }
    }

    @Test("A field with a format or formatter changes the value, and ignores what it can't read")
    func formats() throws {
        let backend = mount(Numbers())
        let fields = backend.findWidgets { $0.descriptor.kind == .textField }
        #expect(fields.map(\.descriptor.properties.placeholder) == ["Count", "Other", "Price", "Whole"])
        #expect(fields.map(\.descriptor.properties.text) == ["3", "5", "1.5", "2"])
        backend.enterText(fields[2].handle, text: "2.25")
        backend.enterText(fields[3].handle, text: "4")
        backend.enterText(fields[0].handle, text: "8")
        backend.enterText(fields[1].handle, text: "9")
        backend.enterText(fields[1].handle, text: "x")
        #expect(texts(backend) == ["8 9 2.25 4"])
    }

    private struct Sized: View {
        @TepCore.State private var size = 12
        var body: some View { Stepper("Size", value: $size, in: 1...20, step: 1, format: .number) }
    }

    @Test("A stepper with a format shows its value in a field")
    func stepper() throws {
        let backend = mount(Sized())
        let stepper = try #require(backend.findFirst(kind: .stepper)).handle
        backend.setDoubleValue(stepper, value: 13)
        let field = try #require(backend.findFirst(kind: .textField))
        #expect(field.descriptor.properties.text == "13")
        backend.enterText(field.handle, text: "7")
        #expect(backend.findFirst(kind: .stepper)?.descriptor.properties.doubleValue == 7)
    }

    @Test("Styles without a body of their own reach the control by name")
    func names() {
        func name(_ view: some View, _ kind: WidgetKind) -> [String?] {
            mount(view).findWidgets { $0.descriptor.kind == kind }.map { $0.descriptor.properties.listStyleName ?? $0.descriptor.properties.pickerStyleName }
        }
        func plain() -> some ListStyle { .plain }
        #expect(name(List { Text("a") }.listStyle(plain()), .list) == ["plain"])
        #expect(name(List { Text("a") }.listStyle(InsetListStyle(alternatesRowBackgrounds: true)), .list) == ["inset"])
        let picker = Picker("P", selection: .constant(1)) { Text("a").tag(1) }
        #expect(name(picker.pickerStyle(.radioGroup), .picker) == ["inline"])
        #expect(name(picker.pickerStyle(SegmentedPickerStyle()), .picker) == ["segmented"])
        #expect(name(picker.pickerStyle(WheelPickerStyle()), .picker) == ["wheel"])
        #expect(name(picker.pickerStyle(.wheel), .picker) == ["wheel"])
    }

    @Test("safeAreaInset puts its content at the edge that it names")
    func safeAreaInset() {
        #expect(texts(mount(Text("page").safeAreaInset(edge: .top) { Text("bar") })) == ["bar", "page"])
        #expect(texts(mount(Text("page").safeAreaInset(edge: .bottom) { Text("bar") })) == ["page", "bar"])
        struct Sized: TepCore.View {
            @TepCore.Environment(\.controlSize) var size
            var body: some TepCore.View { Text(size.rawValue) }
        }
        #expect(texts(mount(HStack { Sized(); Sized().controlSize(.small) })) == ["regular", "small"])
        let bar = mount(Button("Go") {}.buttonStyle(.accessoryBarAction)).findFirst(kind: .button)?.descriptor.properties
        #expect(bar?.buttonStyleName == "bordered" && bar?.controlSize == .small)
        #expect(texts(mount(Text("page").safeAreaBar(edge: .top) { Text("bar") })) == ["bar", "page"])
        #expect(texts(mount(Text("page").safeAreaInset(edge: .leading) { Text("bar") })) == ["bar", "page"])
    }
}
