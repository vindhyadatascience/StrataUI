import Combine
import SwiftUI

/// Screens that device_test.py opens with links, such as tepuitest://screen/controls.
/// Each `Text` that it reads is "name value"; what it measures has an accessibility label.
struct Screens: View {
    let name: String

    var body: some View {
        switch name {
        case "controls": ControlsScreen()
        case "dates": DatesScreen()
        case "state": StateScreen()
        case "lists": ListsScreen()
        case "covers": CoversScreen()
        case "chat": ChatScreen()
        case "columns": ColumnsScreen()
        case "drawing": DrawingScreen()
        case "layout": LayoutScreen()
        case "motion": MotionScreen()
        default: Text(verbatim: "no screen \(name)")
        }
    }
}

private struct ControlsScreen: View {
    @State private var fruit = "Apple"
    @State private var range = "Day"
    @State private var volume = 0.0
    @State private var count = 0
    @State private var notes = ""
    @State private var secret = ""
    @State private var submitted = "no"

    var body: some View {
        VStack {
        Text(verbatim: "values \(fruit) \(range) \(count) \(secret.count) \(submitted)")
        Text(verbatim: "volume \(Int(volume * 100))")
        Text(verbatim: "notes \(notes)")
        Form {
            Section("Controls") {
                Picker("Fruit", selection: $fruit) {
                    ForEach(["Apple", "Pear", "Plum"], id: \.self) { Text($0) }
                }
                Picker("Range", selection: $range) {
                    ForEach(["Day", "Week"], id: \.self) { Text($0) }
                }
                .pickerStyle(.segmented)
                Slider(value: $volume)
                Stepper("Count", value: $count, in: 0...1)
                ProgressView(value: 0.25)
                Gauge(value: 0.4) { Text("Fuel") }
                SecureField("Secret", text: $secret)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { submitted = "yes" }
                TextEditor(text: $notes)
                    .frame(height: 80)
                    .accessibilityLabel("Notes")
            }
        }
        }
    }
}

private struct DatesScreen: View {
    @State private var date = Calendar.current.date(from: DateComponents(year: 2024, month: 5, day: 10, hour: 12))!
    @State private var days: Set<DateComponents> = []

    var body: some View {
        ScrollView {
            Text(verbatim: "day \(Calendar.current.component(.day, from: date)) month \(Calendar.current.component(.month, from: date))")
            Text(verbatim: "days \(days.count)")
            DatePicker("Due", selection: $date, displayedComponents: .date)
            MultiDatePicker("Days", selection: $days)
        }
    }
}

@Observable private final class Counter {
    var count = 0
    var name = "a"
}

private final class OldCounter: ObservableObject {
    @Published var count = 0
}

private struct WidthKey: PreferenceKey {
    static let defaultValue = 0
    static func reduce(value: inout Int, nextValue: () -> Int) { value += nextValue() }
}

private struct StateScreen: View {
    @State private var counter = Counter()
    @StateObject private var old = OldCounter()
    @State private var log = ""
    @State private var received = 0
    @State private var sum = 0
    @State private var showsPart = true

    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: "observable \(counter.count) \(counter.name)")
            Text(verbatim: "object \(old.count) received \(received)")
            Text(verbatim: "log\(log)")
            Text(verbatim: "sum \(sum)")
            ObservableControls(counter: counter)
            ObjectControls(old: old)
            FromEnvironment().environmentObject(old)
            if showsPart {
                Text("part")
                    .onAppear { log += " appeared" }
                    .onDisappear { log += " disappeared" }
            }
            Button("Remove part") { showsPart = false }
            HStack {
                Text("one").preference(key: WidthKey.self, value: 1)
                Text("two").preference(key: WidthKey.self, value: 2)
            }
            .onPreferenceChange(WidthKey.self) { sum = $0 }
        }
        .onReceive(old.$count) { received = $0 * 10 }
    }
}

private struct ObservableControls: View {
    @Bindable var counter: Counter
    var body: some View {
        Button("Count") { counter.count += 1 }
        Toggle("Rename", isOn: Binding(get: { counter.name == "b" }, set: { counter.name = $0 ? "b" : "a" }))
        Stepper("By binding", value: $counter.count)
    }
}

private struct ObjectControls: View {
    @ObservedObject var old: OldCounter
    var body: some View { Button("Count old") { old.count += 1 } }
}

private struct FromEnvironment: View {
    @EnvironmentObject private var old: OldCounter
    var body: some View { Text(verbatim: "environment \(old.count)") }
}

private struct ListsScreen: View {
    @State private var rows = ["Ada", "Ben", "Cy"]
    @State private var action = "none"

    var body: some View {
        NavigationStack {
            List {
                Text(verbatim: "rows \(rows.joined(separator: ","))")
                Text(verbatim: "action \(action)")
                ForEach(rows, id: \.self) { Text(verbatim: "row \($0)") }
                    .onDelete { rows.remove(atOffsets: $0) }
                Text("Hold me").contextMenu {
                    Button("Copy it") { action = "copied" }
                }
                Text("Press long").onLongPressGesture { action = "pressed" }
                Text("With badge").badge(7)
            }
            .listStyle(.insetGrouped)
            .toolbar { EditButton() }
            .navigationTitle("Names")
            .navigationBarTitleDisplayMode(.large)
        }
    }
}

private struct ColumnsScreen: View {
    @State private var plant: String?
    var body: some View {
        NavigationSplitView {
            List(["Rose", "Fern"], id: \.self, selection: $plant) { Text(verbatim: $0) }
                .navigationTitle("Plants")
        } detail: {
            VStack {
                Text(verbatim: "this is \(plant ?? "nothing")")
                NavigationLink("More", destination: Text("more about it"))
            }
        }
    }
}

private struct ChatScreen: View {
    @State private var count = 100
    var body: some View {
        VStack {
            Button("Say more") { count += 1 }
            List(0..<count, id: \.self) { Text(verbatim: "message \($0)") }.defaultScrollAnchor(.bottom)
        }
    }
}

private struct CoversScreen: View {
    @State private var covers = false
    @State private var inspects = false
    @State private var closed = 0

    var body: some View {
        VStack {
            Text(verbatim: "closed \(closed)")
            Menu("Bare menu") { Button("Set it") { closed = 10 } }.menuStyle(.borderlessButton)
            Button("Cover") { covers = true }
            Button("Inspect") { inspects.toggle() }
            ContentUnavailableView("Nothing here", systemImage: "tray", description: Text("Add something"))
        }
        .fullScreenCover(isPresented: $covers, onDismiss: { closed += 1 }) { Cover() }
        .inspector(isPresented: $inspects) { Text("in the inspector") }
    }
}

private struct Cover: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View { Button("Close cover") { dismiss() } }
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

private struct DrawingScreen: View {
    private let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                red.swatch("color")
                Color.black.opacity(0.5).swatch("opacity")
                Rectangle().foregroundStyle(blue).swatch("style")
                Rectangle().fill(.tint).tint(blue).swatch("tint")
            }
            HStack {
                LinearGradient(colors: [red, blue], startPoint: .leading, endPoint: .trailing).swatch("linear")
                RadialGradient(colors: [red, blue], center: .center, startRadius: 0, endRadius: 20).swatch("radial")
                AngularGradient(colors: [red, blue], center: .center).swatch("angular")
                MeshGradient(width: 2, height: 2, points: [[0, 0], [1, 0], [0, 1], [1, 1]], colors: [red, blue, red, blue])
                    .swatch("mesh")
            }
            HStack {
                Canvas { context, size in
                    context.fill(Path(CGRect(x: 0, y: 0, width: size.width / 2, height: size.height)), with: .color(red))
                }
                .swatch("canvas")
                red.clipShape(Circle()).swatch("clip")
                Color.white.border(blue, width: 6).swatch("border")
                Color.white.overlay(alignment: .trailing) { blue.frame(width: 20) }.swatch("overlay")
            }
            HStack(spacing: 30) {
                Color.white.shadow(color: .black, radius: 4, y: 4).swatch("shadow")
                Rectangle().fill(red).frame(width: 60, height: 10).transformEffect(CGAffineTransform(translationX: 0, y: 15))
                    .frame(width: 60, height: 40, alignment: .top).swatch("transform")
            }
            HStack {
                Triangle().fill(red).swatch("custom")
                Circle().trim(from: 0, to: 0.5).stroke(blue, lineWidth: 8).swatch("ring")
                UnevenRoundedRectangle(topLeadingRadius: 20).fill(red).swatch("uneven")
                VStack { Triangle() }.foregroundStyle(blue).swatch("inherited")
            }
            HStack {
                Path { path in
                    path.move(to: CGPoint(x: 30, y: 20))
                    path.addArc(center: CGPoint(x: 30, y: 20), radius: 20, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
                }
                .fill(red).swatch("slice")
                red.frame(width: 30, height: 10).rotationEffect(.degrees(90), anchor: .topLeading).swatch("turned")
                Circle().fill(blue).swatch("circle")
                Color.white.swatch("blank")
            }
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(verbatim: "tenths \(Int(context.date.timeIntervalSince1970 * 10) % 10000)")
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white)
    }
}

private extension View {
    func swatch(_ name: String) -> some View {
        frame(width: 60, height: 40).accessibilityElement().accessibilityLabel(name)
    }
}

private struct LayoutScreen: View {
    @State private var vertical = false

    var body: some View {
        VStack(spacing: 10) {
            let layout = vertical ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
            layout {
                Text("first")
                Text("second")
            }
            Button("Turn") { vertical.toggle() }
            Color.red.aspectRatio(3, contentMode: .fit).frame(width: 150).accessibilityElement().accessibilityLabel("aspect")
            ViewThatFits {
                Text("far too wide for this").fixedSize().frame(width: 5000)
                Text("fits")
            }
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(0..<50) { Text(verbatim: "column \($0)").containerRelativeFrame(.horizontal, count: 2, spacing: 0) }
                }
            }
            .frame(height: 40)
            Text("above")
            Divider()
            Text("below")
            LazyHGrid(rows: [GridItem(.fixed(30)), GridItem(.fixed(30))]) {
                ForEach(0..<4) { Text(verbatim: "cell \($0)") }
            }
            .frame(height: 80)
            Text("a long text that keeps to its own width").fixedSize().frame(width: 40).accessibilityLabel("fixed")
            Text("under the bars").ignoresSafeArea()
            HStack {
                Text("starts")
                Spacer()
                Text("ends")
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
    }
}

/// Counts the frames that it is shown in.
private struct FrameCount: View, Animatable {
    static var count = 0
    var animatableData: Double
    var body: some View {
        Self.count += 1
        return Color.clear.frame(width: 1, height: 1)
    }
}

private struct MotionScreen: View {
    @State private var on = false
    @State private var pulses = false
    @State private var kicks = 0
    @State private var result = "waiting"
    private let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)

    private func track(_ name: String, @ViewBuilder _ content: () -> some View) -> some View {
        Color.white.frame(width: 300, height: 24).overlay(alignment: .leading, content: content).accessibilityLabel(name)
    }

    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: "motion \(result)")
            Button("Go") {
                FrameCount.count = 0
                withAnimation(.linear(duration: 4)) { on = true } completion: { result = "frames \(FrameCount.count)" }
            }
            Button("Pulse") { withAnimation(.linear(duration: 0.9).repeatForever()) { pulses = true } }
            Button("Kick") { kicks += 1 }
            FrameCount(animatableData: on ? 1 : 0)
            track("grows") { red.frame(width: on ? 300 : 0, height: 24) }
            track("moves") { red.frame(width: 30, height: 24).offset(x: on ? 270 : 0) }
            track("colors") { (on ? blue : red).frame(width: 300, height: 24) }
            track("draws") { Wipe(fraction: on ? 1 : 0).fill(red).frame(width: 300, height: 24) }
            track("pulses") { red.frame(width: pulses ? 300 : 0, height: 24) }
            track("kicks") {
                red.frame(width: 30, height: 24).keyframeAnimator(initialValue: 0.0, trigger: kicks) { $0.offset(x: $1) } keyframes: { _ in
                    MoveKeyframe(135)
                    LinearKeyframe(135, duration: 4)
                    LinearKeyframe(270, duration: 0.2)
                }
            }
        }
        .background(Color.white)
    }
}

private struct Wipe: Shape {
    var fraction: CGFloat
    var animatableData: CGFloat {
        get { fraction }
        set { fraction = newValue }
    }
    func path(in rect: CGRect) -> Path { Path(CGRect(x: 0, y: 0, width: rect.width * fraction, height: rect.height)) }
}
