import Combine
import PhotosUI
import SwiftUI
import MapKit
import TipKit

/// Screens that device_test.py opens with links, such as tepuitest://screen/controls.
/// Each `Text` that it reads is "name value"; what it measures has an accessibility label.
struct Screens: View {
    let name: String

    var body: some View {
        switch name {
        case "controls": ControlsScreen()
        case "dates": DatesScreen()
        case "state": StateScreen()
        case "rowMenus": RowMenusScreen()
        case "lists": ListsScreen()
        case "picks": PicksScreen()
        case "listDetails": ListDetailsScreen()
        case "places": PlacesScreen()
        case "layers": LayersScreen()
        case "form": FormScreen()
        case "several": SeveralScreen()
        case "search": SearchScreen()
        case "files": FilesScreen()
        case "hidingBars": HidingBarsScreen()
        case "easier": EasierScreen()
        case "rows": RowsScreen()
        case "covers": CoversScreen()
        case "backgrounds": BackgroundsScreen()
        case "tips": TipsScreen()
        case "map": MapScreen()
        case "chat": ChatScreen()
        case "control-styles": ControlStylesScreen()
        case "clocks": ClocksScreen()
        case "gradients": GradientsScreen()
        case "columns": ColumnsScreen()
        case "menus": AppSceneView(GardenApp())
        case "paths": PathsScreen()
        case "tree": TreeScreen()
        case "system": SystemScreen()
        case "effects": EffectsScreen()
        case "styles": StylesScreen()
        case "drawing": DrawingScreen()
        case "charts": ChartsScreen()
        case "chartLabels": ChartLabelsScreen()
        case "boxes": BoxesScreen()
        case "tableOutline": TableOutlineScreen()
        case "listSections": ListSectionsScreen()
        case "listIndex": ListIndexScreen()
        case "scrollStops": ScrollStopsScreen()
        case "containerShapes": ContainerShapesScreen()
        case "rowDrops": RowDropsScreen()
        case "projection": ProjectionScreen()
        case "arrangements": ArrangementsScreen()
        case "windowTabs": WindowTabsScreen()
        case "tabEditing": TabEditingScreen()
        case "drafts": DraftsScreen()
        case "symbolEffects": SymbolEffectsScreen()
        case "textChange": TextChangeScreen()
        case "chartTouch": ChartTouchScreen()
        case "sliders": SlidersScreen()
        case "reorder": ReorderScreen()
        case "dragItems": DragItemsScreen()
        case "anchors": AnchorsScreen()
        case "alignmentCases": AlignmentCasesScreen()
        case "textRenderer": TextRendererScreen()
        case "richText": RichTextScreen()
        case "finding": FindingScreen()
        case "keys": KeysScreen()
        case "clipboardImages": ClipboardImagesScreen()
        case "layoutCases": LayoutCasesScreen()
        case "scrolling": ScrollingScreen()
        case "layout": LayoutScreen()
        case "spacers": SpacersScreen()
        case "commands": CommandsScreen()
        case "textDetails": TextDetailsScreen()
        case "forms": FormsScreen()
        case "modifierForms": ModifierFormsScreen()
        case "canvasLayers": CanvasLayersScreen()
        case "canvasSymbols": CanvasSymbolsScreen()
        case "narrow": NarrowScreen()
        case "phoneBars": PhoneBarsScreen()
        case "back": BackScreen()
        case "quickTyping": QuickTypingScreen()
        case "returnKey": ReturnKeyScreen()
        case "openSheet": OpenSheetScreen()
        case "severalWindows": SeveralWindowsScreen()
        case "lostFocus": LostFocusScreen()
        case "ownLayout": OwnLayoutScreen()
        case "limits": LimitsScreen()
        case "frames": FramesScreen()
        case "links": LinksScreen()
        case "smallControls": SmallControlsScreen()
        case "dialogOptions": DialogOptionsScreen()
        case "barsAndTabs": BarsAndTabsScreen()
        case "ratios": RatiosScreen()
        case "ownMotion": OwnMotionScreen()
        case "gestures": GesturesScreen()
        case "pinned": PinnedScreen()
        case "services": ServicesScreen()
        case "locked": LockedScreen()
        case "ownStyles": OwnStylesScreen()
        case "motion": MotionScreen()
        case "drawnImages": DrawnImagesScreen()
        case "fonts": FontsScreen()
        case "shortcuts": ShortcutsScreen()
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

/// Several views without a stack around them, in the window and in a sheet.
private struct SeveralScreen: View {
    @State private var showsMore = false
    @State private var showsSheet = false

    var body: some View {
        Button("Toggle more") { showsMore.toggle() }
            .sheet(isPresented: $showsSheet) {
                Text(verbatim: "sheet one")
                Text(verbatim: "sheet two")
            }
        if showsMore {
            Text(verbatim: "second view")
            Button("Open sheet") { showsSheet = true }
        }
    }
}

private struct RowsScreen: View {
    struct Item: Identifiable { let id: Int }

    var body: some View {
        VStack(spacing: 0) {
            Table((0..<4).map(Item.init)) {
                TableColumn("Cell") { item in Text(verbatim: "cell \(item.id)") }
            }
            .tableStyle(.bordered)
            .frame(height: 260)
            List {
                ForEach(0..<4, id: \.self) { Text(verbatim: "line \($0)") }
                Text(verbatim: "at the edge").listRowInsets(EdgeInsets())
                ForEach(0..<2, id: \.self) { Text(verbatim: "backed \($0)") }
                    .listRowBackground(HStack(spacing: 0) { Color(red: 1, green: 0, blue: 0); Color(red: 0, green: 0, blue: 1) })
                HStack { Text(verbatim: "far in") }.listRowInsets(EdgeInsets(top: 0, leading: 100, bottom: 0, trailing: 0))
            }
        }
        .alternatingRowBackgrounds()
    }
}

/// With tiles of its own, all of one color, so that no server is asked.
private struct MapScreen: View {
    @State private var position = MapCameraPosition.region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 10, longitude: 20), latitudinalMeters: 130_000, longitudinalMeters: 130_000))
    @State private var chosen: String?
    @State private var east = 0.0
    @State private var tiles: MapTileSource?

    var body: some View {
        VStack {
            Text(verbatim: "map \(chosen ?? "none") \(position.positionedByUser ? "moved" : "still") \(east > 20.1 ? "east" : "start")")
            if let tiles {
                Map(position: $position, selection: $chosen) {
                    Marker("Falls", coordinate: CLLocationCoordinate2D(latitude: 10, longitude: 20)).tint(Color(red: 0, green: 0, blue: 1)).tag("falls")
                }
                .onMapCameraChange { east = $0.camera.centerCoordinate.longitude }
                .mapTileSource(tiles)
                .frame(width: 300, height: 300)
            }
        }
        .task {
            let cyan = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNg+P8fAAMBAf+2EqLVAAAAAElFTkSuQmCC"
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("tile.png")
            try? Data(base64Encoded: cyan)?.write(to: file)
            tiles = MapTileSource(urlTemplate: file.absoluteString, credit: "© Test maps", creditURL: URL(string: "https://example.com"))
        }
    }
}

private struct SortTip: Tip {
    @Parameter static var isReady: Bool = false
    var title: Text { Text(verbatim: "Hold to sort") }
    var message: Text? { Text(verbatim: "Then drag") }
    var image: Image? { Image(systemName: "star") }
    var rules: [Rule] { #Rule(Self.$isReady) { $0 } }
}

private struct MoreTip: Tip {
    var title: Text { Text(verbatim: "There is more") }
    var actions: [Action] { Action(id: "learn", title: "Learn") }
}

private struct TipsScreen: View {
    @State private var action = "none"

    var body: some View {
        VStack(spacing: 16) {
            Text(verbatim: "tips \(SortTip().status == .invalidated(.tipClosed) ? "closed" : "open") \(action)")
            TipView(SortTip(), arrowEdge: .bottom)
            Button("Get ready") { SortTip.isReady = true }
            Text(verbatim: "anchor").popoverTip(SortTip().shouldDisplay || !SortTip.isReady ? nil : MoreTip()) {
                action = $0.id
                MoreTip().invalidate(reason: .actionPerformed)
            }
        }
        .task { try? Tips.configure() }
    }
}

private struct BackgroundsScreen: View {
    var body: some View {
        NavigationStack {
            VStack {
                Text(verbatim: "in front")
                List {
                    Text(verbatim: "loud").badge(41)
                    Text(verbatim: "quiet").badge(42).badgeProminence(.decreased)
                }
            }
            .containerBackground(Color(red: 0, green: 0, blue: 1), for: .navigation)
            .navigationTitle("Backed")
        }
    }
}

private struct FilesScreen: View {
    @State private var picksFolder = false
    @State private var folder = "none"
    @State private var photos: [PhotosPickerItem] = []
    @State private var picksEither = false
    @State private var either = "none"

    var body: some View {
        VStack {
            Text(verbatim: "folder \(folder)")
            Text(verbatim: "either \(either)")
            Button("Pick either") { picksEither = true }
                .fileImporter(isPresented: $picksEither, allowedContentTypes: [.folder, .json], allowsMultipleSelection: false) { result in
                    either = (try? result.get().first?.lastPathComponent) ?? "failed"
                } onCancellation: {
                    either = "cancelled"
                }
            Button("Pick folder") { picksFolder = true }
                .fileImporter(isPresented: $picksFolder, allowedContentTypes: [.folder]) { result in
                    do {
                        let url = try result.get()
                        let inside = try FileManager.default.subpathsOfDirectory(atPath: url.path).sorted()
                        folder = "\(url.lastPathComponent): \(inside.joined(separator: " "))"
                    } catch {
                        folder = error.localizedDescription
                    }
                }
            Text(verbatim: "photos \(photos.count)")
            PhotosPicker("Pick photos", selection: $photos, matching: .images)
        }
    }
}

private struct SearchScreen: View {
    @State private var query = ""

    var body: some View {
        Text(verbatim: "query [\(query)]")
            .searchable(text: $query, prompt: "Find fruit")
            .searchSuggestions {
                ForEach(["apple", "pear"], id: \.self) { fruit in
                    Text(verbatim: "try \(fruit)").searchCompletion(fruit)
                }
            }
    }
}

private struct FormScreen: View {
    @State private var name = "Ada"
    @State private var color = "Red"
    @State private var hasSounds = true

    var body: some View {
        VStack {
        Form {
            TextField("Name", text: $name)
            Section("Look") {
                Picker("Main color", selection: $color) { Text("Red").tag("Red"); Text("Blue").tag("Blue") }
                LabeledContent("Version", value: "1.2")
                Toggle("Sounds", isOn: $hasSounds)
                Toggle(isOn: $hasSounds) { Label("Built label", systemImage: "star") }
            }
            Button("Save changes") {}
        }
        .formStyle(.columns)
        .padding()
        HStack {
            Toggle("Hidden toggle", isOn: $hasSounds)
            Stepper("Hidden stepper", value: .constant(1))
        }
        .labelsHidden()
        }
    }
}

/// Typing puts a view under the field.
private struct LayersScreen: View {
    @State private var text = ""

    var body: some View {
        ZStack {
            if !text.isEmpty { Text("below").offset(y: -120) }
            TextField("Layered", text: $text)
            Text(verbatim: "typed \(text)").offset(y: 120)
        }
    }
}

/// Sections of 460, with a header of 40 that stays and a footer of 20 that doesn't; below it a grid with a section.
private struct PinnedScreen: View {
    @State private var place = ScrollPosition()
    @State private var across = ScrollPosition()
    private let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)

    var body: some View {
        VStack {
            HStack {
                Button("To 200") { place.scrollTo(y: 200); across.scrollTo(x: 200) }
                Button("To 440") { place.scrollTo(y: 440) }
            }
            ScrollView {
                LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                    ForEach(0..<4) { index in
                        Section {
                            Color.white.frame(height: 400)
                        } header: {
                            red.frame(height: 40)
                        } footer: {
                            blue.frame(height: 20)
                        }
                    }
                }
            }
            .scrollPosition($place)
            .frame(height: 200)
            .accessibilityElement()
            .accessibilityLabel("down")
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0, pinnedViews: [.sectionHeaders, .sectionFooters]) {
                    Section {
                        Color.white.frame(width: 1000, height: 60)
                    } header: {
                        red.frame(width: 40, height: 60)
                    } footer: {
                        blue.frame(width: 20, height: 60)
                    }
                }
            }
            .scrollPosition($across)
            .frame(width: 300, height: 60)
            .accessibilityElement()
            .accessibilityLabel("across")
            LazyVGrid(columns: [GridItem(), GridItem()], spacing: 0) {
                Section { blue.frame(height: 40); red.frame(height: 40) } header: { red.frame(height: 40) }
            }
            .frame(height: 80)
            .accessibilityElement()
            .accessibilityLabel("grid")
        }
    }
}

private struct PlacesScreen: View {
    @State private var line: Int?
    @State private var place = ScrollPosition()
    @State private var offset = 0

    var body: some View {
        VStack {
            Text(verbatim: "line \(line ?? -1)")
            Text(verbatim: "place \(place.viewID(type: Int.self) ?? -1) by \(place.isPositionedByUser ? "user" : "app") at \(offset)")
            HStack {
                Button("Line 60") { line = 60 }
                Button("Point 500") { place.scrollTo(y: 500) }
            }
            ScrollView {
                LazyVStack(spacing: 0) { ForEach(0..<100) { Text(verbatim: "a\($0)").frame(height: 40) } }.scrollTargetLayout()
            }
            .scrollPosition(id: $line)
            ScrollView {
                VStack(spacing: 0) { ForEach(0..<100) { Text(verbatim: "b\($0)").frame(height: 40) } }.scrollTargetLayout()
            }
            .scrollPosition($place)
            .onScrollGeometryChange(for: Int.self, of: { Int($0.contentOffset.y.rounded()) }) { _, new in offset = new }
        }
    }
}

private struct PicksScreen: View {
    @State private var picks: Set<Int> = [1]

    var body: some View {
        VStack {
            Text(verbatim: "picks \(picks.sorted())")
            List(selection: $picks) {
                Text("One").tag(1)
                Text("Two").tag(2)
                Section("More") { Text("Three").tag(3) }
            }
        }
    }
}

private struct RowMenusScreen: View {
    @State private var selection: String?
    @State private var action = "none"

    var body: some View {
        VStack {
            Text(verbatim: "chosen \(selection ?? "none")")
            Text(verbatim: "did \(action)")
            List(["Ada", "Ben"], id: \.self, selection: $selection) { Text(verbatim: "pick \($0)") }
                .contextMenu(forSelectionType: String.self) { items in
                    Button("Remove") { action = "remove \(items.joined())" }
                }
            List(["Cy", "Di"], id: \.self, selection: $selection) { Text(verbatim: "open \($0)") }
                .contextMenu(forSelectionType: String.self) { _ in
                    Button("Rename") {}
                } primaryAction: { action = "open \($0.joined())" }
        }
    }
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
                Text("Swipe me").swipeActions { Button("Toss", role: .destructive) { action = "tossed" } }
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

private struct ListDetailsScreen: View {
    private struct Item: Identifiable { let id: Int; var name: String }
    @State private var items = ["Oak", "Elm", "Ash"].enumerated().map { Item(id: $0.offset, name: $0.element) }
    @State private var added = 0

    var body: some View {
        VStack {
            Text(verbatim: "trees \(items.map(\.name).joined(separator: ","))")
            EditButton()
            List($items, editActions: .all) { $item in Text(verbatim: "tree \(item.name)") }.frame(height: 260)
            List {
                Section("Spaced") {
                    Color(red: 1, green: 0, blue: 0).frame(height: 40).listRowInsets(EdgeInsets()).accessibilityLabel("upper")
                    Color(red: 1, green: 0, blue: 0).frame(height: 40).listRowInsets(EdgeInsets()).accessibilityLabel("lower")
                }
                .sectionActions { Button("Add \(added)") { added += 1 } }
            }
            .listStyle(.insetGrouped)
            .listRowSpacing(30)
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

/// The scenes of an app besides its main window, and the commands of its menus.
private struct GardenApp: App {
    var body: some Scene {
        AlertScene("Frost", isPresented: Bindable(Garden.shared).isFreezing) { Button("Cover") { Garden.shared.log += " covered" } }
        WindowGroup { GardenView() }
            .commands {
                SidebarCommands()
                CommandMenu("Garden") { Button("Water") { Garden.shared.log += " watered" }.keyboardShortcut("w") }
                CommandGroup(after: .newItem) { Button("Plant") { Garden.shared.log += " planted" } }
            }
        Window("Almanac", id: "almanac") { Text("moon phases") }
        WindowGroup("Bed", for: Int.self) { number in
            Button("bed \(number.wrappedValue ?? 0)") { number.wrappedValue = (number.wrappedValue ?? 0) + 1 }
        }
        Settings { Text("watering times") }
    }
}

@Observable private final class Garden {
    @MainActor static let shared = Garden()
    var log = ""
    var isFreezing = false
}

private struct GardenView: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        NavigationView {
            VStack {
                Text(verbatim: "garden\(Garden.shared.log)")
                Button("Open almanac") { openWindow(id: "almanac") }
                Button("Open settings") { openSettings() }
                SettingsLink { Text("Preferences") }
                Button("Open bed") { openWindow(value: 4) }
                Button("Freeze") { Garden.shared.isFreezing = true }
                NavigationLink("Beds", destination: Text("four beds"))
            }
            Text("the second column")
        }
    }
}

private struct PathsScreen: View {
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            VStack {
                Text(verbatim: "depth \(path.count)")
                Button("Go deep") { path.append(1); path.append("two") }
                NavigationLink("By value", value: 3)
            }
            .navigationDestination(for: Int.self) { number in
                Text(verbatim: "number \(number)").navigationBarBackButtonHidden(number == 3)
            }
            .navigationDestination(for: String.self) { word in
                VStack {
                    Text(verbatim: "word \(word)")
                    Button("To the root") { path = NavigationPath() }
                }
            }
        }
    }
}

private struct Branch: Identifiable {
    let id: String
    var children: [Branch]?
}

private struct Shout: ViewModifier {
    @State private var times = 0
    func body(content: Content) -> some View {
        HStack {
            content
            Button(times == 0 ? "Shout" : "shouted \(times)") { times += 1 }
        }
    }
}

private struct WideButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.frame(width: 200, height: 60)
            .background(configuration.isPressed ? Color(red: 0, green: 0, blue: 1) : Color(red: 1, green: 0, blue: 0))
    }
}

private struct TreeScreen: View {
    @State private var refreshed = 0
    @State private var pressed = 0

    var body: some View {
        List {
            Text(verbatim: "refreshed \(refreshed) pressed \(pressed)")
            OutlineGroup([Branch(id: "root", children: [Branch(id: "leaf")])], children: \.children) { Text(verbatim: $0.id) }
            Group {
                Text("in a group")
                Text("also in it")
            }
            .foregroundStyle(.red)
            Text("quiet").modifier(Shout())
            Button { pressed += 1 } label: { Text("wide") }.buttonStyle(WideButton()).accessibilityLabel("wide button")
        }
        .refreshable { refreshed += 1 }
    }
}

private struct NoteKey: FocusedValueKey { typealias Value = String }
private struct NoteBindingKey: FocusedValueKey { typealias Value = Binding<String> }

private extension FocusedValues {
    var note: String? {
        get { self[NoteKey.self] }
        set { self[NoteKey.self] = newValue }
    }
    var noteBinding: Binding<String>? {
        get { self[NoteBindingKey.self] }
        set { self[NoteBindingKey.self] = newValue }
    }
}

private struct FocusReader: View {
    @FocusedValue(\.note) private var note
    @FocusedBinding(\.noteBinding) private var text
    var body: some View {
        Text(verbatim: "focused \(note ?? "nothing")")
        Button("Change focused") { text = "changed" }
    }
}

private struct ServicesScreen: View {
    @State private var note = "draft"
    @State private var keys = ""
    @State private var aloneKeys = ""
    @FocusState private var hasKeys: Bool

    var body: some View {
        VStack {
            Text(verbatim: "keys\(keys)")
            FocusReader()
            Text(verbatim: "note \(note)")
            TextField("Note", text: $note).textFieldStyle(.plain)
                .focusedValue(\.note, "the note").focusedValue(\.noteBinding, $note)
            Text("Press keys here").focusable().focused($hasKeys)
                .onKeyPress(.downArrow) { keys += " down"; return .handled }
            Text(verbatim: "focusable alone\(aloneKeys)").focusable().onKeyPress(.downArrow) { aloneKeys += " down"; return .handled }
            Button("Take keys") { hasKeys = true }
            ShareLink("Send it", item: "words to share")
            Button("Explained") {}.help("what it is for")
        }
    }
}

private struct StylesScreen: View {
    @State private var opened = "nothing"
    private let name = "*Ann*"

    var body: some View {
        VStack(spacing: 20) {
            Text(verbatim: "opened \(opened)")
            Text("Hi **\(name)**, _read_ `this` ~~now~~")
            Text("[the whole text is a link](app://whole)")
            (Text("MM").font(.system(size: 60)).foregroundColor(Color(red: 1, green: 0, blue: 0))
                + Text("MM").font(.system(size: 60)).foregroundColor(Color(red: 0, green: 0, blue: 1)))
                .accessibilityLabel("two colors")
        }
        .environment(\.openURL, OpenURLAction { url in
            opened = url.absoluteString
            return .handled
        })
    }
}

private struct SystemScreen: View {
    @State private var picture: UIImage?
    @State private var info = "no picture"
    @State private var activity: (any NSObjectProtocol)?

    var body: some View {
        VStack {
            Text(verbatim: info)
            Button("Stay on") { UIApplication.shared.isIdleTimerDisabled = true }
            Button("May go off") { UIApplication.shared.isIdleTimerDisabled = false }
            Button("Vibrate") {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                info = "vibrated"
            }
            Button("Draw") {
                let renderer = ImageRenderer(content: Drawing())
                renderer.scale = 2
                picture = renderer.pngData.flatMap { UIImage(data: $0) }
                info = renderer.cgImage.map { "picture \($0.width) x \($0.height)" } ?? "nothing drawn"
            }
            Button("Quit") { NSApplication.shared.terminate(nil) }
            if let picture { Image(uiImage: picture).accessibilityLabel("the picture") }
        }
    }

    /// Red on the left, and on the right a part that is cyan once it knows its width.
    private struct Drawing: View {
        var body: some View {
            HStack(spacing: 0) {
                Color(red: 1, green: 0, blue: 0)
                GeometryReader { proxy in
                    Color(red: 0, green: proxy.size.width == 60 ? 1 : 0, blue: 1)
                }
            }
            .frame(width: 120, height: 60)
        }
    }
}

private struct GesturesScreen: View {
    @State private var drag = "not dragged"
    @State private var taps = "not tapped"
    @State private var choice = "none"
    @GestureState private var isPressing = false

    var body: some View {
        VStack {
            Text(verbatim: drag)
            Text(verbatim: taps)
            Text("tap here").frame(width: 200, height: 60).background(Color.gray.opacity(0.3)).gesture(
                TapGesture(count: 2).exclusively(before: TapGesture()).onEnded { value in
                    if case .first = value { taps = "tapped twice" } else { taps = "tapped once" }
                }
            )
            HStack {
                Button("First") { taps = "button" }.highPriorityGesture(TapGesture().onEnded { taps = "gesture first" })
                Button("Masked") { taps = "button" }.highPriorityGesture(TapGesture().onEnded { taps = "gesture" }, including: .subviews)
            }
            Picker("Tree", selection: $choice) {
                Text("None").tag("none")
                Section("Tall") { Text("Fir").tag("fir") }
            }
            ScrollView {
                VStack {
                    Text(isPressing ? "held" : "drag here").frame(maxWidth: .infinity, minHeight: 300).background(Color.gray.opacity(0.3)).gesture(
                        LongPressGesture().sequenced(before: DragGesture())
                            .updating($isPressing) { value, state, _ in if case .second = value { state = true } }
                            .onEnded { value in
                                guard case .second(true, let drag?) = value else { return }
                                self.drag = drag.translation.height < -50 ? "dragged up" : "dragged a little"
                            }
                    )
                    ForEach(0..<30) { Text(verbatim: "below \($0)") }
                }
            }
        }
    }
}

/// Comes from the left and leaves to the right.
private struct Passing: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View { content.offset(x: 300 * phase.value) }
}

/// Moves by a part of its own width.
private struct Push: GeometryEffect {
    var part: Double
    var animatableData: Double {
        get { part }
        set { part = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: size.width * part, y: 0)) }
}

/// Goes halfway at once, and stays there for a time.
private struct Halfway: CustomAnimation {
    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
        guard time < 10 else { return nil }
        var half = value
        half.scale(by: 0.5)
        return half
    }
}

private struct OwnMotionScreen: View {
    @State private var shows = false
    @State private var isPushed = false
    private let start = Date()
    private let red = Color(red: 1, green: 0, blue: 0)

    var body: some View {
        VStack(spacing: 8) {
            Text("own motion")
            Button("Pass") { withAnimation(.linear(duration: 10)) { shows.toggle() } }
            Button("Push") { withAnimation(Animation(Halfway())) { isPushed = true } }
            Color.white.frame(width: 300, height: 30).overlay(alignment: .leading) {
                if shows { red.frame(width: 300, height: 30).transition(Passing()) }
            }
            .clipped().accessibilityLabel("passing")
            Color.white.frame(width: 300, height: 30).overlay(alignment: .leading) {
                red.frame(width: 300, height: 30).modifier(Push(part: isPushed ? 1 : 0))
            }
            .clipped().accessibilityLabel("pushed")
            TimelineView(.explicit([start, start + 1, start + 2])) { Text("entry \(Int($0.date.timeIntervalSince(start).rounded()))") }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white)
    }
}

private struct EffectsScreen: View {
    @State private var shows = false
    @State private var moved = false
    @State private var page = 0
    @Namespace private var space
    private let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)

    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: "page \(page)")
            Button("Show") { withAnimation(.linear(duration: 10)) { shows.toggle() } }
            // Long, as it can be ten seconds until an emulator's picture is taken.
            Button("Match") { withAnimation(.linear(duration: 40)) { moved = true } }
            Color.white.frame(width: 300, height: 30).overlay(alignment: .leading) {
                if shows { red.frame(width: 300, height: 30).transition(.move(edge: .leading)) }
            }
            .clipped().accessibilityLabel("arrives")
            Color.white.frame(width: 300, height: 30).overlay(alignment: moved ? .trailing : .leading) {
                if moved {
                    blue.matchedGeometryEffect(id: "box", in: space).frame(width: 30, height: 30)
                } else {
                    blue.matchedGeometryEffect(id: "box", in: space).frame(width: 30, height: 30)
                }
            }
            .accessibilityLabel("matched")
            Color.white.frame(width: 300, height: 30).overlay(alignment: .leading) {
                red.frame(width: 30, height: 30).visualEffect { content, proxy in content.offset(x: proxy.size.width * 4) }
            }
            .accessibilityLabel("effect")
            ProgressView().progressViewStyle(.circular).accessibilityLabel("circular")
            ProgressView(value: 0.5).progressViewStyle(.linear).accessibilityLabel("linear")
            TabView(selection: $page) {
                Text("first page").tag(0)
                Text("second page").tag(1)
            }
            .tabViewStyle(.page).frame(height: 160)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { Color.white.ignoresSafeArea().accessibilityElement().accessibilityLabel("everywhere") }
    }
}

private struct GradientsScreen: View {
    var body: some View {
        VStack(spacing: 20) {
            Text("gradients")
            Group {
                Text("███████").font(.system(size: 40)).accessibilityLabel("painted text")
                Image(systemName: "stop.fill").font(.system(size: 80)).accessibilityLabel("painted symbol")
                Rectangle().frame(width: 200, height: 60).accessibilityLabel("painted shape")
            }
            .foregroundStyle(LinearGradient(
                stops: [.init(color: red, location: 0.3), .init(color: blue, location: 0.7)], startPoint: .leading, endPoint: .trailing
            ))
        }
    }
    private let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
}

private struct ClocksScreen: View {
    private let start = Date()
    var body: some View {
        VStack {
            Text("clocks")
            Text("Left \(timerInterval: start...start.addingTimeInterval(4000))")
            Text(.currentDate, format: .stopwatch(startingAt: start.addingTimeInterval(-3600), maxPrecision: .seconds(1)))
            Text(start.addingTimeInterval(-90_061), style: .relative)
            Text(.currentDate, format: .offset(to: start.addingTimeInterval(-40_000_000)))
            Text(.currentDate, format: .reference(to: start.addingTimeInterval(-7300)))
            ProgressView(timerInterval: start...start.addingTimeInterval(60)).frame(width: 200)
        }
        .environment(\.locale, Locale(identifier: "en_US"))
    }
}

private struct ControlStylesScreen: View {
    @State private var log = "nothing"
    @State private var note = "a plain note"
    var body: some View {
        VStack {
            Text("did \(log)")
            ControlGroup("Edit") {
                Button("Cut") { log = "cut" }
                Button("Copy") { log = "copy" }
            }
            .controlGroupStyle(.menu)
            TextEditor(text: $note).textEditorStyle(.plain).frame(height: 90)
            TabView { Text("first card"); Text("second card") }
                .tabViewStyle(.page(indexDisplayMode: .never)).frame(height: 120)
            ArrangementView { Text("primary") } secondary: { Text("secondary") }
                .arrangementViewStyle(.split.axes(.horizontal)).frame(height: 60)
                // With the compact width of a phone there would only be the primary view.
                .environment(\.horizontalSizeClass, .regular)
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

/// Stops at every 250 points.
private struct Steps: ScrollTargetBehavior {
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let up: FloatingPointRoundingRule = context.velocity.dx > 0 ? .up : .down
        target.rect.origin.x = (target.rect.minX / 250).rounded(up) * 250
    }
}

private struct ScrollingScreen: View {
    @State private var steps = 0
    @State private var shown: [Int] = []
    @State private var offset = 0
    @State private var height = 0
    @State private var across = 0
    @State private var isTopVisible = false
    @State private var phases = 0
    @State private var phase = ScrollPhase.idle

    var body: some View {
        VStack {
            Text(verbatim: "scrolled \(offset) of \(height)")
            ScrollView(.horizontal) {
                HStack(spacing: 0) { ForEach(0..<20) { Text(verbatim: "tile \($0)").frame(width: 100, height: 40) } }.scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .onScrollGeometryChange(for: Int.self, of: { Int($0.contentOffset.x.rounded()) }) { _, new in across = new }
            Text(verbatim: "across \(across) top \(isTopVisible)")
            ScrollView(.horizontal) {
                HStack(spacing: 0) { ForEach(0..<20) { Text(verbatim: "step \($0)").frame(width: 100, height: 40) } }.scrollTargetLayout()
            }
            .scrollTargetBehavior(Steps())
            .onScrollTargetVisibilityChange(idType: Int.self, threshold: 0.9) { shown = $0 }
            .onScrollGeometryChange(for: Int.self, of: { Int($0.contentOffset.x.rounded()) }) { _, new in steps = new }
            Text(verbatim: "steps \(steps) from \(shown.first ?? -1)")
            Text(verbatim: "phase \(phase.rawValue) after \(phases)")
            Text("stars").accessibilityRepresentation { Text("three of five stars") }
            ScrollView {
                LazyVStack(spacing: 0) { ForEach(0..<100) { line in
                        Text(verbatim: "line \(line)").frame(height: 40)
                            .scrollTransition { effect, phase in effect.scaleEffect(phase.isIdentity ? 1 : 0.5) }
                            .onScrollVisibilityChange { if line == 0 { isTopVisible = $0 } }
                    } }
            }
            .onScrollGeometryChange(for: CGRect.self, of: { CGRect(origin: $0.contentOffset, size: $0.contentSize) }) { _, new in
                offset = Int(new.minY)
                height = Int(new.height)
            }
            .onScrollPhaseChange { _, new in
                phase = new
                phases += 1
            }
        }
    }
}

private struct DrawingScreen: View {
    private let halves: String = {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("halves.png")
        try? Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAABQAAAAUCAIAAAAC64paAAAAHUlEQVR42mP4z8CAB+GV/M8wqnlU86jmUc0DqxkAoz+OgGX8fzkAAAAASUVORK5CYII=")?.write(to: file)
        return file.path
    }()
    /// A catalog with an image of 60 pixels for a screen of three pixels to the point: red, and blue in the dark.
    private let assets: Bundle? = {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("drawing-assets")
        let set = folder.appendingPathComponent("Assets.xcassets/logo.imageset")
        try? FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
        for (name, color) in [("light", [255, 0, 0, 255] as [UInt8]), ("dark", [0, 0, 255, 255])] {
            try? TepRasterImageEncoder.encodePNG(rgba: Data((0..<3600).flatMap { _ in color }), width: 60, height: 60)?
                .write(to: set.appendingPathComponent("\(name).png"))
        }
        try? Data("""
            {"images": [{"idiom": "universal", "scale": "3x", "filename": "light.png"},
                {"idiom": "universal", "scale": "3x", "filename": "dark.png", "appearances": [{"appearance": "luminosity", "value": "dark"}]}]}
            """.utf8).write(to: set.appendingPathComponent("Contents.json"))
        return Bundle(path: folder.path)
    }()
    private let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                let logo = Image("logo", bundle: assets)
                logo.accessibilityElement().accessibilityLabel("asset")
                logo.environment(\.colorScheme, .dark).accessibilityElement().accessibilityLabel("darkAsset")
                logo.renderingMode(.template).foregroundStyle(blue).accessibilityElement().accessibilityLabel("template")
                Text(logo).accessibilityElement().accessibilityLabel("assetText")
            }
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
                Circle().fill(MeshGradient(
                    width: 3, height: 2, points: [[0, 0], [0.2, 0], [1, 0], [0, 1], [0.2, 1], [1, 1]], colors: [red, blue, red, red, blue, red]
                ))
                .swatch("meshCircle")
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
            HStack {
                let striped = Image(decorativeRGBA: Data((0..<100).flatMap { $0 % 10 < 5 ? [255, 0, 0, 255] : [0, 0, 255, 255] }), width: 10, height: 10)
                striped.resizable(resizingMode: .tile).swatch("tiles")
                striped.resizable(capInsets: EdgeInsets(top: 0, leading: 5, bottom: 0, trailing: 4)).swatch("caps")
                striped.resizable().swatch("plain")
                Circle().fill(ImagePaint(image: striped, scale: 2)).swatch("paint")
                striped.accessibilityElement().accessibilityLabel("natural")
                Image(filePath: halves).accessibilityElement().accessibilityLabel("naturalFile")
            }
            HStack {
                // 20 x 20, the left half red and the right half blue: over all of it, and in its own size in the middle.
                Canvas { context, size in
                    var copy = context
                    copy.translateBy(x: 0, y: 500)
                    copy.fill(Path(CGRect(origin: .zero, size: size)), with: .color(red))
                    context.draw(Image(filePath: halves), in: CGRect(origin: .zero, size: size))
                }
                .swatch("stretched")
                Text("\(Image(filePath: halves))\(Image(filePath: halves))").swatch("inText")
                Text(Image(systemName: "circle.fill")).font(.system(size: 30)).foregroundColor(blue).swatch("symbolText")
                Canvas { context, size in context.draw(Image(filePath: halves), at: CGPoint(x: size.width / 2, y: size.height / 2)) }
                    .swatch("centered")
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
                red.clipShape(Triangle()).swatch("cut")
            }
            HStack {
                Rectangle().stroke(LinearGradient(colors: [red, blue], startPoint: .leading, endPoint: .trailing), lineWidth: 8).swatch("lineRing")
                Rectangle().stroke(AngularGradient(colors: [red, blue], center: .center), lineWidth: 8).swatch("sweepRing")
                EllipticalGradient(colors: [red, blue]).swatch("elliptical")
                AngularGradient(colors: [red, blue], center: .center, startAngle: .zero, endAngle: .degrees(180)).swatch("halfSweep")
            }
            HStack {
                Rectangle().inset(by: 10).fill(red).swatch("inset")
                Path { $0.addRect(CGRect(x: 0, y: 0, width: 60, height: 40)); $0.addRect(CGRect(x: 20, y: 10, width: 20, height: 20)) }
                    .fill(red, style: FillStyle(eoFill: true)).swatch("hole")
                Path { $0.addRect(CGRect(x: 0, y: 0, width: 60, height: 40)); $0.addEllipse(in: CGRect(x: 20, y: 10, width: 20, height: 20)) }
                    .fill(red, style: FillStyle(eoFill: true)).swatch("roundHole")
                Rectangle().size(width: 20, height: 40).offset(x: 60).fill(blue).swatch("beside")
            }
            HStack {
                red.mask(alignment: .leading) { Rectangle().frame(width: 30, height: 40) }.swatch("mask")
                red.colorInvert().swatch("inverted")
                ZStack { Color(red: 0, green: 1, blue: 1); Color(red: 1, green: 0, blue: 1).blendMode(.multiply) }.swatch("blended")
            }
            HStack {
                red.grayscale(1).swatch("gray")
                Text(verbatim: "XXXXXXXX").redacted(reason: .placeholder).swatch("redacted")
                Color.white.frame(width: 60, height: 40).overlay(alignment: .leading) {
                    red.frame(width: 20, height: 40).alignmentGuide(.leading) { $0.width - 60 }
                }
                .swatch("guided")
                red.frame(width: 60, height: 30).rotation3DEffect(.degrees(70), axis: (x: 0, y: 1, z: 0)).swatch("spun")
            }
            Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow { red.frame(width: 160, height: 12); red.frame(width: 40, height: 12) }
                GridRow { red.frame(width: 40, height: 12); blue.frame(width: 20, height: 12).gridColumnAlignment(.trailing) }
                GridRow { blue.frame(width: 40, height: 12).gridCellColumns(2).gridCellAnchor(.trailing) }
            }
            .accessibilityElement().accessibilityLabel("grid")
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

/// Styles that an app writes, and gauges.
private struct OwnStylesScreen: View {
    private struct Card: GroupBoxStyle {
        func makeBody(configuration: Configuration) -> some View {
            VStack { configuration.label; configuration.content }.padding(8).background(Color.yellow)
        }
    }

    private struct Folding: DisclosureGroupStyle {
        func makeBody(configuration: Configuration) -> some View {
            VStack {
                Button { configuration.isExpanded.toggle() } label: { configuration.label }
                if configuration.isExpanded { configuration.content }
            }
        }
    }

    private struct Underlined: TextFieldStyle {
        func _body(configuration: TextField<Self._Label>) -> some View {
            VStack(spacing: 2) { configuration; Color.red.frame(height: 3) }
        }
    }

    @State private var name = ""
    @State private var size = 12

    var body: some View {
        VStack(spacing: 12) {
            Text("typed \(name)").safeAreaInset(edge: .top) { Text("above it") }
            TextField("Styled", text: $name).textFieldStyle(Underlined())
            GroupBox("Carded") { Text("in the card") }.groupBoxStyle(Card())
            DisclosureGroup("Fold") { Text("unfolded") }.disclosureGroupStyle(Folding())
            Gauge(value: 0.4) { Text("Heat") } currentValueLabel: { Text("40%") } minimumValueLabel: { Text("0") } maximumValueLabel: { Text("9") }
            HStack(spacing: 30) {
                Gauge(value: 0.4) { Text("Heat") } currentValueLabel: { Text("41") }.gaugeStyle(.accessoryCircular)
                Gauge(value: 0.7) { Text("Heat") } currentValueLabel: { Text("71") }.gaugeStyle(.accessoryCircularCapacity).tint(.red)
            }
            HStack(spacing: 20) {
                ForEach([LineCap.butt, .round, .square], id: \.self) { cap in
                    Path { $0.move(to: CGPoint(x: 20, y: 10)); $0.addLine(to: CGPoint(x: 40, y: 10)) }
                        .stroke(Color.red, style: StrokeStyle(lineWidth: 12, lineCap: cap))
                        .frame(width: 60, height: 20).background(Color.white)
                        .accessibilityElement().accessibilityLabel("line \(cap)")
                }
            }
            Stepper("Size", value: $size, in: 1...20, format: .number)
        }
        .padding()
    }
}

/// `scrollDisabled` on a scroll view and a list, a style of labeled contents, and `alert(item:)`.
private struct LockedScreen: View {
    private struct Problem: Identifiable { let id: String }

    private struct Boxed: LabeledContentStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack { Text("styled"); configuration.label; configuration.content }
        }
    }

    @State private var isLocked = true
    @State private var problem: Problem?

    var body: some View {
        VStack(spacing: 10) {
            Button(isLocked ? "Unlock" : "Lock") { isLocked.toggle() }
            Button("Break") { problem = Problem(id: "disk") }
            LabeledContent("Name", value: "Ada").labeledContentStyle(Boxed())
            Group {
                ScrollView { VStack { ForEach(0..<40, id: \.self) { Text("line \($0)").frame(height: 30) } } }.frame(height: 180)
                List(0..<40, id: \.self) { Text("row \($0)") }.frame(height: 180)
            }
            .scrollDisabled(isLocked)
        }
        .alert(item: $problem) { Alert(title: Text("Broken " + $0.id)) }
    }
}

/// Views of a fixed ratio in what a stack, a frame and a scroll view offer, as in docs/conformance/layout.md.
private struct RatiosScreen: View {
    private var canvas: some View {
        Canvas { context, size in context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.red)) }
    }

    private func named(_ name: String, _ view: some View) -> some View {
        view.accessibilityElement().accessibilityLabel(name)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ratios")
            HStack(spacing: 8) {
                VStack(spacing: 0) { named("square", canvas).aspectRatio(1, contentMode: .fit); Spacer() }.frame(width: 120, height: 180)
                VStack(spacing: 0) {
                    named("reader", GeometryReader { _ in Color.blue }).aspectRatio(1, contentMode: .fit)
                    Spacer()
                }.frame(width: 120, height: 180)
            }
            HStack(spacing: 0) { named("inRow", canvas).aspectRatio(1, contentMode: .fit); Spacer() }.frame(width: 200, height: 100)
            HStack(spacing: 8) {
                VStack(spacing: 0) {
                    named("share", Color.green).aspectRatio(1, contentMode: .fit)
                    named("rest", Color.orange)
                }.frame(width: 120, height: 160)
                named("framed", Color.red).aspectRatio(1, contentMode: .fit).frame(width: 120, height: 60)
            }
            ScrollView { named("scrolled", canvas).aspectRatio(2, contentMode: .fit) }.frame(width: 200, height: 150)
        }
    }
}

/// A tab view with something under its pages, and a search with scopes.
private struct BarsAndTabsScreen: View {
    @State private var text = ""
    @State private var scope = "everything"
    @State private var tab = 1

    var body: some View {
        TabView(selection: $tab) {
            Tab("Find", systemImage: "magnifyingglass", value: 1) {
                Text("in \(scope)").frame(maxWidth: .infinity, maxHeight: .infinity)
                    .searchable(text: $text, prompt: "Look for")
                    .searchScopes($scope) {
                        Text("Everything").tag("everything")
                        Text("Favorites").tag("favorites")
                    }
            }
            Tab("Other", systemImage: "star", value: 2) { Text("other page") }
        }
        .tabViewBottomAccessory { Text("now playing") }
    }
}

/// An alert with a field, an icon and a box to tick.
private struct DialogOptionsScreen: View {
    @State private var isShown = true
    @State private var name = ""
    @State private var isSuppressed = false
    @State private var renamed = "nothing"

    var body: some View {
        VStack {
            Text("renamed \(renamed)")
            Text(isSuppressed ? "never again" : "ask again")
        }
        .alert("Rename it", isPresented: $isShown) {
            TextField("New name", text: $name)
            Button("Do it") { renamed = name }.disabled(name.isEmpty)
            Button("Leave it", role: .cancel) {}
        } message: {
            Text("Give it a name")
        }
        .dialogSeverity(.critical)
        .dialogSuppressionToggle("Never ask", isSuppressed: $isSuppressed)
    }
}

/// Settings of labels and buttons.
private struct SmallControlsScreen: View {
    private enum Title: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.top] }
    }
    private static let title = VerticalAlignment(Title.self)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("small controls")
            Label("near", systemImage: "star")
            Label("far", systemImage: "star").labelIconToTitleSpacing(60)
            Button("wide") {}.buttonSizing(.flexible)
            Button("small") {}
            HStack(alignment: Self.title) {
                VStack {
                    Text("above").frame(height: 60)
                    Text("left").alignmentGuide(Self.title) { $0[VerticalAlignment.center] }
                }
                Text("right").font(.largeTitle).alignmentGuide(Self.title) { $0[VerticalAlignment.center] }
            }
        }
        .padding()
    }
}

/// What is selected in a field, and suggestions for one.
private struct TextDetailsScreen: View {
    @State private var text = "first word"
    @State private var selection: TextSelection?
    @State private var fruit = ""

    private var selected: String {
        guard let selection, case .selection(let range) = selection.indices, range.upperBound <= text.endIndex else { return "nothing" }
        return selection.isInsertion ? "at \(text.distance(from: text.startIndex, to: range.lowerBound))" : String(text[range])
    }

    var body: some View {
        VStack(spacing: 8) {
            Text("selected \(selected)")
            Button("Select word") { selection = text.range(of: "word").map(TextSelection.init(range:)) }
            TextField("text", text: $text, selection: $selection)
            TextField("fruit", text: $fruit)
                .textInputSuggestions(["apple", "apricot", "banana"].filter { fruit.isEmpty || $0.hasPrefix(fruit) }, id: \.self) {
                    Text("try \($0)").textInputCompletion($0)
                }
            Text("fruit \(fruit)")
        }
    }
}

/// Focus that a view prefers, copy and paste with a keyboard, and what is submitted.
private struct CommandsScreen: View {
    @Namespace private var scope
    @Environment(\.resetFocus) private var resetFocus
    @FocusState private var isCardFocused: Bool
    @FocusState private var isSearching: Bool
    @State private var first = ""
    @State private var second = ""
    @State private var query = ""
    @State private var pasted = "nothing"
    @State private var submitted = 0
    @State private var searches = 0

    var body: some View {
        VStack(spacing: 8) {
            Text("pasted \(pasted), submitted \(submitted), searched \(searches)")
            Text("search \(isSearching ? "on" : "off")")
            TextField("first", text: $first)
            TextField("second", text: $second).prefersDefaultFocus(in: scope)
            HStack {
                Button("Reset") { resetFocus(in: scope) }
                Button("Card") { isCardFocused = true }
                Button("Find") { isSearching = true }
            }
            Text("a card")
                .padding(12)
                .focused($isCardFocused)
                .copyable(["from the card"])
                .pasteDestination(for: String.self) { pasted = $0.joined() }
            Text("found").searchable(text: $query)
        }
        .searchFocused($isSearching)
        .onSubmit { submitted += 1 }
        .onSubmit(of: .search) { searches += 1 }
    }
}

/// A `Spacer` beside something that fills.
private struct SpacersScreen: View {
    @State private var text = ""

    private func part(_ color: Color, _ name: String) -> some View { color.accessibilityElement().accessibilityLabel(name) }

    var body: some View {
        VStack {
            Text("spacers")
            VStack(spacing: 0) { part(.red, "one"); Spacer(minLength: 0) }.frame(width: 100, height: 100)
            VStack(spacing: 0) { part(.red, "two"); Spacer(minLength: 20) }.frame(width: 100, height: 100)
            VStack(spacing: 0) { part(.red, "three"); part(.blue, "four"); Spacer(minLength: 0) }.frame(width: 100, height: 100)
            HStack(spacing: 0) { TextField("field", text: $text); Spacer(minLength: 0) }.frame(width: 200)
            VStack(spacing: 0) {
                part(.green, "top").frame(height: 10)
                Color.red.frame(width: 10, height: 10).padding(20).frame(minWidth: 100, minHeight: 80)
                part(.green, "between").frame(height: 10)
                Color.red.frame(width: 10, height: 10).frame(minWidth: 100, minHeight: 80).padding(20)
                part(.green, "bottom").frame(height: 10)
            }
        }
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
            Color.clear.frame(width: 100, height: 40).overlay {
                ViewThatFits(in: .vertical) {
                    Text("too tall").frame(height: 60)
                    Text("low enough").frame(height: 20)
                }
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

/// What the person has set up to use the phone more easily.
struct EasierScreen: View {
    @Environment(\.accessibilityReduceMotion) private var isCalm
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var sound = NSSound(named: "Tink")
    @State private var played = "no sound yet"

    var body: some View {
        VStack {
            Button("Play") {
                sound?.play()
                played = "playing"
            }
            Text(played)
                .task(id: played) {
                    while played == "playing" {
                        try? await Task.sleep(for: .milliseconds(100))
                        if sound?.isPlaying == false { played = "the sound is over" }
                    }
                }
            Text(isCalm ? "few animations" : "all animations")
            Text(contrast == .increased ? "more contrast" : "usual contrast")
        }
    }
}

/// Bars that go away while a page is scrolled, a title with a menu, and a tab for searching.
struct HidingBarsScreen: View {
    @State private var tab = "pages"
    @State private var renamed = 0
    @State private var query = ""
    @State private var selection: TextSelection?

    var body: some View {
        TabView(selection: $tab) {
            Tab("Pages", systemImage: "doc", value: "pages") {
                NavigationStack {
                    ScrollView {
                        VStack { ForEach(1..<60) { Text("line \($0)").frame(maxWidth: .infinity, minHeight: 40) } }
                    }
                    .navigationTitle("Renamed \(renamed)")
                    .toolbarTitleAlignment(.center)
                    .toolbarTitleMenu { Button("Rename") { renamed += 1 } }
                    .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
                }
            }
            Tab("Sidebar", systemImage: "sidebar.left", value: "sidebar") { Text("side") }.tabPlacement(.sidebarOnly)
            Tab("Find", systemImage: "magnifyingglass", value: "find", role: .search) {
                Text(selection == nil ? "nothing selected" : "something selected")
                    .searchable(text: $query)
                    .searchSelection($selection)
            }
            Tab("Small", systemImage: "circle", value: "small") {
                Text("small page").searchable(text: $query, prompt: "Look").searchToolbarBehavior(.minimize)
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewSearchActivation(.searchTabSelection)
    }
}

/// Older and rarer forms of the controls, and pages that a value shows.
private struct FormsScreen: View {
    struct Thing: Identifiable {
        let id: Int
        var isOn: Bool
    }

    @State private var things = [Thing(id: 1, isOn: true), Thing(id: 2, isOn: false)]
    @State private var steps = 0
    @State private var last = "nothing"
    @State private var isOpen = false
    @State private var isShown = false
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 12) {
                Text(verbatim: "steps \(steps), last \(last), on \(things.filter(\.isOn).count)")
                Text(verbatim: "open \(isOpen) \(isShown)")
                Stepper("Steps", onIncrement: { steps += 1 }, onDecrement: steps > 0 ? { steps -= 1 } : nil)
                Toggle("Both", sources: $things, isOn: \.isOn)
                Menu("Save") { Button("Save as") { last = "save as" } } primaryAction: { last = "save" }
                NavigationLink("Old link", destination: Text(verbatim: "old page"), isActive: $isOpen)
                Button("Show page") { isShown = true }
            }
            .padding()
            .navigationDestination(isPresented: $isShown) {
                VStack {
                    Text(verbatim: "shown page")
                    Button("Next") { path.append(5) }
                }
            }
            .navigationDestination(for: Int.self) { Text(verbatim: "page \($0)") }
        }
    }
}

/// Rarer forms of the view modifiers.
private struct ModifierFormsScreen: View {
    struct Thing: Identifiable {
        let id: Int
        let name: String
    }

    @State private var item: Thing?
    @State private var presses: [String] = []
    @State private var query = ""
    @State private var isSearching = false
    @State private var tokens: [Thing] = []
    @State private var offered = [Thing(id: 1, name: "red"), Thing(id: 2, name: "blue")]
    @State private var name = ""
    @FocusState private var hasFocus: Bool

    var body: some View {
        VStack(spacing: 10) {
            Text(verbatim: "search \(isSearching) '\(query)' \(tokens.map(\.name).joined())")
            Text(verbatim: "pressed \(presses.joined(separator: " "))")
            HStack {
                Button("Find") { isSearching = true }
                Button("Stop") { isSearching = false }
                Button("Leave") { hasFocus = false }
                Button("Ask") { item = Thing(id: 7, name: "seven") }
            }
            TextField("Name", text: $name).focused($hasFocus)
            Text(verbatim: "hold me")
                .padding()
                .onLongPressGesture { presses.append("long") } onPressingChanged: { presses.append($0 ? "down" : "up") }
            HStack(spacing: 0) {
                Color(red: 1, green: 0, blue: 1).colorMultiply(Color(red: 1, green: 1, blue: 0))
                    .accessibilityLabel("multiplied")
                Color.clear
                    .background(LinearGradient(
                        colors: [Color(red: 1, green: 0, blue: 0), Color(red: 0, green: 0, blue: 1)], startPoint: .leading, endPoint: .trailing))
                    .accessibilityLabel("gradient")
            }
            .frame(height: 60)
            Text(verbatim: "page")
                .searchable(text: $query, tokens: $tokens, suggestedTokens: $offered, isPresented: $isSearching, prompt: "Find") {
                    Text(verbatim: "token \($0.name)")
                }
        }
        .padding()
        .alert("About", item: $item) { _ in Button("Close") {} } message: { Text(verbatim: "number \($0.name)") }
    }
}
