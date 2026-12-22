import Foundation
#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
#endif
import Testing
import TepCore

private extension Color {
    /// Verifies `Color` extensions remain `nonisolated` in Swift 6 (matching Apple SwiftUICore.Color).
    static func strataTestNonisolatedTint() -> Color {
        Color(red: 0.1, green: 0.5, blue: 0.9, opacity: 0.8)
    }
}

/// Verifies `@AppStorage`, `@SceneStorage`, and `@FocusedValue` structs can be constructed from `nonisolated` contexts.
private struct NonisolatedStorageHolder {
    @AppStorage("pass7.nonisolated.flag") var flag: Bool = true
    @SceneStorage("pass7.nonisolated.note") var note: String = "draft"
    @FocusedValue(\.pass7SampleFocus) var focused: String?
}

private struct Pass7SampleFocusKey: FocusedValueKey {
    typealias Value = String
}

private extension FocusedValues {
    var pass7SampleFocus: String? {
        get { self[Pass7SampleFocusKey.self] }
        set { self[Pass7SampleFocusKey.self] = newValue }
    }
}

@Suite("SwiftUI Drop-In Compatibility: ViewModifier, ShapeStyle, Font/Color, Controls & Layout")
@MainActor
struct SwiftUICompatibilityTests {

    private struct CardModifier: ViewModifier {
        let cornerRadius: CGFloat
        func body(content: Content) -> some View {
            content
                .padding(12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).stroke(Color.gray.opacity(0.3), lineWidth: 1))
        }
    }

    private struct FlowStubLayout: Layout {
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
            let totalWidth = subviews.reduce(CGFloat(0)) { $0 + $1.sizeThatFits(proposal).width }
            return CGSize(width: totalWidth, height: 32)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
            var x = bounds.minX
            for subview in subviews {
                let size = subview.sizeThatFits(proposal)
                subview.place(at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading, proposal: proposal)
                x += size.width
            }
        }
    }

    private struct CompatibilityDemoView: View {
        @State private var enabled = false
        @State private var changeCount = 0
        @State private var lastChangeValue = false
        @ScaledMetric(relativeTo: .body) private var spacing: CGFloat = 10

        var body: some View {
            VStack(alignment: .leading, spacing: spacing) {
                Text(verbatim: "Header")
                    .font(.caption2.weight(.semibold).italic())
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .accessibilityAddTraits(.isHeader)

                Toggle(isOn: $enabled) {
                    Label {
                        Text("Custom Toggle")
                    } icon: {
                        Image(systemName: "checkmark.circle")
                    }
                }
                .labelsHidden()
                .onChange(of: enabled) {
                    changeCount += 1
                }
                .onChange(of: enabled) { newValue in
                    lastChangeValue = newValue
                }

                Menu {
                    Button("Action") {}
                } label: {
                    Text("Options")
                }

                Link(destination: URL(string: "https://example.com")!) {
                    Text("Website")
                }

                Section {
                    Text("Body Row")
                } header: {
                    Text("Section Header")
                } footer: {
                    Text("Section Footer")
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    FlowStubLayout {
                        Text("Chip 1")
                        Text("Chip 2")
                    }
                }
                .modifier(CardModifier(cornerRadius: 12))
                .contentShape(Rectangle())
                .autocorrectionDisabled()
                .submitLabel(.search)
                .allowsHitTesting(true)
                .offset(x: 2, y: 4)

                Text("Changes: \(changeCount) (\(lastChangeValue ? "on" : "off"))")
            }
            .tint(.teal)
        }
    }

    @Test("ViewModifier, Color.opacity, Font.weight/caption2, ShapeStyle, trailing-closure controls, and 0/1-arg onChange work end-to-end")
    func fullCompatibilitySurface() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(CompatibilityDemoView())

        // Verify Color.opacity returns Color (not ModifierView<Color>) with multiplied alpha
        let translucent = Color.black.opacity(0.25)
        #expect(abs(translucent.value.opacity - 0.25) < 0.0001)

        // Verify Font.caption2 & Font.weight(.semibold)
        let headerFont = Font.caption2.weight(.semibold).italic()
        #expect(headerFont.style == .caption2)
        #expect(headerFont.fontWeight == .semibold)
        #expect(headerFont.isItalic == true)

        // Verify mounted controls exist
        let toggle = backend.widgets.values.first { $0.descriptor.kind == .toggle }
        let menu = backend.widgets.values.first { $0.descriptor.kind == .menu }
        let link = backend.widgets.values.first { $0.descriptor.kind == .link }
        let section = backend.widgets.values.first { $0.descriptor.kind == .section }
        #expect(toggle != nil)
        #expect(menu != nil)
        #expect(link != nil)
        #expect(section != nil)
        #expect(section?.children.count == 3) // header + content + footer

        // Flip toggle and confirm both 0-arg and 1-arg .onChange fired!
        backend.setToggle(toggle!.handle, isOn: true)
        reconciler.flushIfNeeded()
        let statusText = backend.widgets.values.first {
            $0.descriptor.kind == .text && ($0.descriptor.properties.text?.hasPrefix("Changes:") == true)
        }
        #expect(statusText?.descriptor.properties.text == "Changes: 1 (on)")
    }

    private struct WidthPreferenceKey: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
    }

    private struct DemoCommands: Commands {
        var body: some Commands {
            CommandMenu("Demo") {
                Button("Run") {}
            }
            CommandGroup(after: .newItem) {
                Button("Duplicate") {}
            }
        }
    }

    @Test("Pass 4 long-tail SwiftUI APIs: ViewThatFits(in:), ShareLink/Stepper labels, ShapeStyle/strokeBorder, AnyLayout, DragGesture, PreferenceKey, Path CG overloads, Commands")
    func longTailCompatibilitySurface() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: 40, y: 20))
        path.addRect(CGRect(x: 2, y: 2, width: 10, height: 10))
        path.closeSubpath()
        #expect(path.elements.count == 4)

        let descriptors = DemoCommands().asCommandDescriptors()
        #expect(descriptors.count == 2)

        struct LongTailView: View {
            @State private var stepVal: Double = 2
            @State private var compactCol: NavigationSplitViewColumn = .sidebar

            var body: some View {
                VStack(spacing: 8) {
                    ViewThatFits(in: .horizontal) {
                        HStack { Text("Wide") }
                        VStack { Text("Compact") }
                    }
                    Stepper(value: $stepVal, in: 0...10, step: 1) {
                        Text("Value: \(Int(stepVal))")
                    }
                    ShareLink(item: URL(string: "https://example.com")!) {
                        Label("Share Link", systemImage: "square.and.arrow.up")
                    }
                    Rectangle()
                        .fill(LinearGradient(colors: [.blue, .teal], startPoint: .leading, endPoint: .trailing))
                        .overlay(Rectangle().strokeBorder(.separator, lineWidth: 1))
                        .background(.background.secondary)
                        .gesture(DragGesture(minimumDistance: 4).onChanged { _ in }.onEnded { _ in })
                        .preference(key: WidthPreferenceKey.self, value: 120)
                        .controlSize(.small)
                        .tracking(0.5)
                        .onSubmit(of: SubmitTriggers.text.union(.search)) {}
                        .onOpenURL { _ in }

                    AnyLayout(HStackLayout(alignment: .top, spacing: 6)) {
                        Text("A")
                        Text("B")
                    }
                    GeometryReader { proxy in
                        let _: CGSize = proxy.size
                        let _: CGRect = proxy.frame(in: .local)
                        Text("Sized")
                    }
                }
                .buttonStyle(.glassProminent)
                .navigationSplitViewStyle(.prominentDetail)
            }
        }

        reconciler.mount(LongTailView())
        #expect(backend.widgets.values.contains { $0.descriptor.kind == .stepper })
        #expect(backend.widgets.values.contains { $0.descriptor.kind == .shape })
    }

    private struct EquatableOnlyKey: Equatable {
        let generation: Int
    }

    private struct TrailingColumnLayoutKey: LayoutValueKey {
        static let defaultValue: Bool = false
    }

    private struct CustomPlainButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .opacity(configuration.isPressed ? 0.6 : 1.0)
        }
    }

    private struct SampleWrapperDocument: FileDocument {
        static let readableContentTypes: [UTType] = [.plainText]
        let payload: Data

        init(payload: Data) {
            self.payload = payload
        }

        init(configuration: ReadConfiguration) throws {
            self.payload = configuration.file.regularFileContents ?? Data()
        }

        func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
            _ = configuration
            return FileWrapper(regularFileWithContents: payload)
        }
    }

    private struct SampleChartDescriptor: AXChartDescriptorRepresentable {
        func makeChartDescriptor() -> AXChartDescriptor {
            AXChartDescriptor(title: "Sample", summary: nil, xAxis: AXNumericDataAxisDescriptor(title: "X", range: 0...1, gridlinePositions: []) { "\($0)" }, yAxis: nil, series: [])
        }
    }

    /// Apple's view modifiers are nonisolated: a `nonisolated extension View` helper may chain them.
    nonisolated private static func chainNonisolatedModifiers<V: View>(_ view: V) -> some View {
        view
            .navigationTitle("Title")
            .help("Tip")
            .autocorrectionDisabled(true)
            .contentShape(Rectangle())
            .contentShape(.interaction, Rectangle())
            .contentTransition(.opacity)
            .formStyle(.grouped)
            .listSectionSeparator(.hidden)
            .alignmentGuide(.leading) { $0[.leading] }
            .alignmentGuide(.top) { $0[.top] }
    }

    nonisolated private static func buildNonisolatedPreviewViews() -> (AnyView, Image, VStack<TupleView<Text, EmptyView>>, Color.Resolved) {
        let wrapped = AnyView(EmptyView())
        let icon = Image(systemName: "star.fill").resizable().aspectRatio(1.5, contentMode: .fit)
        let stack = VStack(spacing: 4) {
            Text("Nonisolated")
            EmptyView()
        }
        let resolved = Color(red: 0.2, green: 0.4, blue: 0.8, opacity: 0.5).resolve(in: EnvironmentValues())
        return (wrapped, icon, stack, resolved)
    }

    @Test("Pass 6 SwiftUI compatibility: nonisolated value inits, Equatable .task(id:), ButtonStyle, LayoutValueKey, ScrollPosition, FileDocument, and standard modifiers")
    func pass6CompatibilitySurface() throws {
        // 1. Verify nonisolated view value construction & Color.resolve(in:)
        let (wrapped, icon, stack, resolved) = Self.buildNonisolatedPreviewViews()
        _ = Self.chainNonisolatedModifiers(Text("Chained"))
        #expect(icon.isResizable == true)
        #expect(icon.contentMode == .fit)
        #expect(stack.spacing == 4)

        // 2. Verify Color.resolve(in:), Color.gradient, and ShapeStyle.opacity
        #expect(abs(resolved.red - 0.2) < 0.001)
        #expect(abs(resolved.opacity - 0.5) < 0.001)
        let grad = Color.blue.gradient
        #expect(grad.resolvedColorValue == Color.blue.value)
        let fadedTint = TintShapeStyle().opacity(0.25)
        #expect(abs((fadedTint.resolvedColorValue?.opacity ?? 0) - 0.25) < 0.001)

        // 3. Verify LayoutValueKey, LayoutSubview subscript, ProposedViewSize(CGSize), and ViewDimensions subscripts
        var subview = LayoutSubview(id: 1)
        #expect(subview[TrailingColumnLayoutKey.self] == false)
        subview[TrailingColumnLayoutKey.self] = true
        #expect(subview[TrailingColumnLayoutKey.self] == true)
        let sizedProposal = ProposedViewSize(CGSize(width: 120, height: 40))
        #expect(sizedProposal.width == 120)
        #expect(sizedProposal.height == 40)
        let dims = ViewDimensions(width: 100, height: 50)
        #expect(dims[.leading] == 0)
        #expect(dims[HorizontalAlignment.center] == 50)
        #expect(dims[VerticalAlignment.center] == 25)
        #expect(dims[.trailing] == 100)
        #expect(dims[.bottom] == 50)

        // 4. Verify FileDocument ReadConfiguration / WriteConfiguration round-trip
        let doc = SampleWrapperDocument(payload: Data("hello".utf8))
        let encoded = try doc.encodeData()
        #expect(String(data: encoded, encoding: .utf8) == "hello")
        let readDoc = try SampleWrapperDocument(
            configuration: FileDocumentReadConfiguration(
                contentType: .plainText,
                file: FileWrapper(regularFileWithContents: encoded)
            )
        )
        #expect(readDoc.payload == encoded)

        // 5. Mount full Pass 6 view tree exercising modifiers, collapsible Section, Equatable .task(id:),
        //    custom ButtonStyle, ContentUnavailableView closures, ScrollPosition, MagnifyGesture, etc.
        struct Pass6View: View {
            let prebuilt: AnyView
            @State private var query = ""
            @State private var expanded = false
            @State private var showExport = false
            @State private var scrollPos = ScrollPosition(edge: .top)
            @Environment(\.requestReview) private var requestReview

            var body: some View {
                VStack(spacing: 8) {
                    prebuilt
                    Text(Date(), style: .date)
                        .fontWeight(.medium)
                        .lineLimit(2, reservesSpace: true)
                        .searchCompletion("query")
                        .hidden()

                    TextField("", text: $query, prompt: Text("Type here"))
                        .textContentType(.emailAddress)

                    ProgressView(value: 0.4) {
                        Text("40%")
                    }

                    Section(isExpanded: $expanded) {
                        Text("Hidden While Collapsed")
                    } header: {
                        Text("Collapsible Header")
                    }

                    ContentUnavailableView {
                        Label("Nothing Here", systemImage: "tray")
                    } description: {
                        Text("Try adjusting filters.")
                    } actions: {
                        Button("Retry") { requestReview() }
                            .buttonStyle(CustomPlainButtonStyle())
                            .buttonBorderShape(.circle)
                    }

                    GlassEffectContainer(spacing: 8) {
                        Image(systemName: "sparkles")
                            .foregroundStyle(Color.blue.gradient)
                            .symbolRenderingMode(.hierarchical)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .aspectRatio(1, contentMode: .fit)
                    .clipped()
                    .background(GeometryReader { _ in Color.clear })
                    .safeAreaInset(edge: .bottom, spacing: 0) { Text("Footer") }
                    .safeAreaPadding(.leading, 8)
                    .layoutValue(key: TrailingColumnLayoutKey.self, value: true)
                    .focusable()
                    .onKeyPress(keys: [.upArrow, .downArrow]) { _ in .handled }
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(.tint.opacity(0.25), lineWidth: 1))
                    .onTapGesture { (_: CGPoint) in }
                    .onContinuousHover { _ in }
                    .gesture(MagnifyGesture().onChanged { _ in })
                    .userActivity("dev.tepui.test", element: "item-1") { _, _ in }
                    .accessibilityChartDescriptor(SampleChartDescriptor())
                    .menuStyle(.button)
                    .menuIndicator(.hidden)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
                    .presentationSizing(.fitted)
                    .scrollContentBackground(.hidden)
                    .contentMargins(.horizontal, 0, for: .scrollContent)
                    .listSectionSeparator(.hidden)
                    .scrollPosition($scrollPos)
                    .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y }) { _, _ in }
                    .fileExporter(
                        isPresented: $showExport,
                        document: SampleWrapperDocument(payload: Data()),
                        contentTypes: [.plainText],
                        onCompletion: { _ in },
                        onCancellation: {}
                    )
                }
                .toolbar {
                    ToolbarItem(placement: .secondaryAction) {
                        Button("More") {}
                    }
                }
                .task(id: EquatableOnlyKey(generation: 1)) {}
            }
        }

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Pass6View(prebuilt: wrapped))

        // Collapsible Section starts collapsed, so "Hidden While Collapsed" is not mounted yet.
        #expect(!backend.widgets.values.contains { $0.descriptor.properties.text == "Hidden While Collapsed" })
        #expect(backend.widgets.values.contains { $0.descriptor.kind == .contentUnavailable })
        #expect(backend.widgets.values.contains { $0.descriptor.kind == .progress })
    }

    nonisolated private static func constructPass7NonisolatedValues() -> (Color, NonisolatedStorageHolder, Double) {
        let tint = Color.strataTestNonisolatedTint()
        let holder = NonisolatedStorageHolder()
        let geom = ScrollGeometry(contentInsets: EdgeInsets(top: 12, leading: 8, bottom: 4, trailing: 8))
        return (tint, holder, geom.contentInsets.top.native)
    }

    @Test("Pass 7 SwiftUI compatibility: nonisolated Color/AppStorage/SceneStorage, EdgeInsets CGFloat, Glass, Namespace, Shape dot-syntax, deleteDisabled, and AppKit bridges")
    func pass7CompatibilitySurface() {
        let (tint, holder, topInsetNative) = Self.constructPass7NonisolatedValues()
        #expect(abs(tint.value.green - 0.5) < 0.001)
        #expect(holder.flag == true)
        #expect(holder.note == "draft")
        #expect(holder.focused == nil)
        #expect(abs(topInsetNative - 12.0) < 0.001)

        // Verify Glass value semantics & Transaction helper
        let interactiveGlass = Glass.regular.tint(.blue).interactive()
        #expect(interactiveGlass.variant == .regular)
        #expect(interactiveGlass.tintColor == .blue)
        #expect(interactiveGlass.isInteractive == true)
        let txResult = withTransaction(Transaction(animation: .easeInOut)) { 42 }
        #expect(txResult == 42)

        struct Pass7View: View {
            @Namespace private var glassNS
            var body: some View {
                VStack(spacing: 8) {
                    Text("Glass Pill")
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .glassEffectID("pill", in: glassNS)
                        .glassEffectUnion(id: "bar", namespace: glassNS)
                        .glassEffectTransition(.matchedGeometry)
                        .matchedGeometryEffect(id: "pill", in: glassNS)
                        .transaction { $0.disablesAnimations = true }

                    Text("Row")
                        .deleteDisabled(true)
                        .moveDisabled(false)
                        .background(.thinMaterial, in: .rect(cornerRadius: 12))

                    Capsule.capsule.fill(.blue)
                    Circle.circle.fill(.green)
                    Ellipse.ellipse.fill(.orange)
                    Rectangle.rect.fill(.red)
                    ContainerRelativeShape.containerRelative.fill(.purple)
                }
            }
        }

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Pass7View())

        let pillWidget = backend.widgets.values.first { $0.descriptor.properties.text == "Glass Pill" }
        #expect(pillWidget != nil)
        #expect(pillWidget?.descriptor.properties.cornerRadius == 9999)
        #expect(pillWidget?.descriptor.properties.backgroundColor != nil)

        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        final class RepresentableTracker {
            var coordinatorCreated = 0
            var made = 0
            var updated = 0
            var dismantled = 0
        }

        struct TrackedNSViewRep: NSViewRepresentable {
            final class Coordinator {
                let tracker: RepresentableTracker
                init(tracker: RepresentableTracker) { self.tracker = tracker }
            }

            let tracker: RepresentableTracker
            let label: String

            func makeCoordinator() -> Coordinator {
                tracker.coordinatorCreated += 1
                return Coordinator(tracker: tracker)
            }

            func makeNSView(context: Context) -> NSView {
                _ = context.coordinator
                tracker.made += 1
                return NSView()
            }

            func updateNSView(_ nsView: NSView, context: Context) {
                _ = (nsView, context.environment)
                tracker.updated += 1
            }

            static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
                _ = nsView
                coordinator.tracker.dismantled += 1
            }
        }

        let tracker = RepresentableTracker()
        let repBackend = MockBackend(autoFlush: true)
        let repReconciler = Reconciler(backend: repBackend)
        repReconciler.mount(
            VStack {
                TrackedNSViewRep(tracker: tracker, label: "first")
                    .frame(width: 100, height: 40)
            }
        )
        #expect(tracker.coordinatorCreated == 1)
        #expect(tracker.made == 1)
        #expect(tracker.updated == 1)
        #expect(tracker.dismantled == 0)

        repReconciler.unmount()
        #expect(tracker.dismantled == 1)

        // Verify Image(nsImage:), Color(nsColor:), and NSColor(_ color: Color) bridges
        let nsColor = NSColor(srgbRed: 0.25, green: 0.5, blue: 0.75, alpha: 0.9)
        let bridgedColor = Color(nsColor: nsColor)
        #expect(abs(bridgedColor.value.red - 0.25) < 0.01)
        #expect(abs(bridgedColor.value.green - 0.5) < 0.01)
        let roundTripped = NSColor(bridgedColor).usingColorSpace(.sRGB)
        #expect(abs(Double(roundTripped?.blueComponent ?? 0) - 0.75) < 0.01)

        let nsImage = NSImage(size: NSSize(width: 4, height: 4))
        let bridgedImage = Image(nsImage: nsImage)
        if case .data = bridgedImage.source {
            // Expected bitmap data source
        } else {
            Issue.record("Expected Image(nsImage:) to produce .data source")
        }
        #endif
    }

    @Test("Conformance corpus Wave A: TabView outer .environmentObject, FormatStyle Text, data List, ForEach($items), Optional RawRepresentable @AppStorage, PreviewProvider, NavigationView, AnyShapeStyle, overloads & IndexSet helpers")
    func conformanceCorpusWaveA() {
        // 1. strata-637.11: TabView preserves .environmentObject & .environment applied outside .tabItem
        final class TabCartStore: TepCore.ObservableObject {
            @TepCore.Published var itemCount = 3
        }

        struct CartTabBody: View {
            @EnvironmentObject var cart: TabCartStore
            @Environment(\.colorScheme) var scheme
            var body: some View {
                Text("Cart: \(cart.itemCount) (\(scheme.rawValue))")
            }
        }

        let cartStore = TabCartStore()
        let tabBackend = MockBackend(autoFlush: true)
        let tabReconciler = Reconciler(backend: tabBackend)
        tabReconciler.mount(
            TabView {
                CartTabBody()
                    .tabItem { Label("Cart", systemImage: "cart") }
                    .environmentObject(cartStore)
                    .environment(\.colorScheme, .dark)
            }
        )
        #expect(tabBackend.widgets.values.contains { $0.descriptor.properties.text == "Cart: 3 (dark)" })

        // 2. strata-7f4.7: Text(_:format:) with Foundation FormatStyle (.currency, .percent)
        let priceText = Text(12.5, format: .currency(code: "USD"))
        let pctText = Text(0.42, format: .percent)
        #expect(priceText.content.contains("12.50") || priceText.content.contains("12,50"))
        #expect(pctText.content.contains("42"))

        // 3. strata-7f4.9: ForEach($items) { $item in } + Binding.init(projectedValue:) (SE-0293)
        struct ToDoItem: Identifiable, Equatable {
            let id: String
            var title: String
            var done: Bool
        }

        struct ToDoListView: View {
            @Binding var items: [ToDoItem]
            var body: some View {
                VStack {
                    ForEach($items) { $todo in
                        Toggle(todo.title, isOn: $todo.done)
                    }
                }
            }
        }

        var todos = [
            ToDoItem(id: "a", title: "Buy milk", done: false),
            ToDoItem(id: "b", title: "Ship TepUI", done: false),
        ]
        let todosBinding = Binding(get: { todos }, set: { todos = $0 })
        let feBackend = MockBackend(autoFlush: true)
        let feReconciler = Reconciler(backend: feBackend)
        feReconciler.mount(ToDoListView(items: todosBinding))
        let toggleWidgets = feBackend.widgets.values
            .filter { $0.descriptor.kind == .toggle }
            .sorted { $0.handle.rawValue < $1.handle.rawValue }
        #expect(toggleWidgets.count == 2)
        feBackend.setToggle(toggleWidgets[1].handle, isOn: true)
        #expect(todos[1].done == true)
        #expect(todos[0].done == false)

        // 4. strata-7f4.8: Data-driven List initializers
        let listBackend = MockBackend(autoFlush: true)
        let listReconciler = Reconciler(backend: listBackend)
        var selectedID: String? = "a"
        let selBinding = Binding(get: { selectedID }, set: { selectedID = $0 })
        listReconciler.mount(
            VStack {
                List(todos) { item in Text(item.title) }
                List(todos, id: \.id) { item in Text("id:\(item.title)") }
                List(todos, selection: selBinding) { item in Text("sel:\(item.title)") }
                List(todosBinding) { $item in Text("bind:\(item.title)") }
            }
        )
        #expect(listBackend.widgets.values.contains { $0.descriptor.properties.text == "Buy milk" })
        #expect(listBackend.widgets.values.contains { $0.descriptor.properties.text == "id:Ship TepUI" })
        #expect(listBackend.widgets.values.contains { $0.descriptor.properties.text == "bind:Buy milk" })

        // 5. strata-7f4.12: @AppStorage with Optional RawRepresentable
        enum LayoutChoice: String { case twoCol, threeCol }
        let prefStore = InMemoryPreferencesStore()
        struct LayoutSettingsView: View {
            @AppStorage("layout.choice") var choice: LayoutChoice?
            var body: some View {
                VStack {
                    Text(choice?.rawValue ?? "unset")
                    Button("Set Three") { choice = .threeCol }
                    Button("Clear") { choice = nil }
                }
            }
        }
        let prefBackend = MockBackend(autoFlush: true)
        let prefReconciler = Reconciler(backend: prefBackend)
        prefReconciler.mount(LayoutSettingsView().environment(\.preferencesStore, prefStore))
        #expect(prefBackend.widgets.values.contains { $0.descriptor.properties.text == "unset" })
        if let setBtn = prefBackend.widgets.values.first(where: { $0.descriptor.properties.title == "Set Three" }) {
            prefBackend.tap(setBtn.handle)
        }
        #expect(prefStore.string(forKey: "layout.choice") == "threeCol")
        #expect(prefBackend.widgets.values.contains { $0.descriptor.properties.text == "threeCol" })
        if let clearBtn = prefBackend.widgets.values.first(where: { $0.descriptor.properties.title == "Clear" }) {
            prefBackend.tap(clearBtn.handle)
        }
        #expect(prefStore.string(forKey: "layout.choice") == nil)
        #expect(prefBackend.widgets.values.contains { $0.descriptor.properties.text == "unset" })

        // 6. strata-7f4.14: Collection remove(atOffsets:) and move(fromOffsets:toOffset:)
        var letters = ["A", "B", "C", "D"]
        letters.move(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        #expect(letters == ["B", "C", "A", "D"])
        letters.remove(atOffsets: IndexSet([1, 3]))
        #expect(letters == ["B", "A"])

        // 7. strata-7f4.3, 7f4.6, 7f4.10, 7f4.11, 7f4.13:
        //    PreviewProvider, NavigationView/bar modifiers, AnyShapeStyle, SymbolVariants,
        //    .listStyle(.insetGrouped/.grouped), .toolbar(_:for:), .scenePadding(),
        //    .alert(presenting:), .searchable(prompt: Text), .focused(nonOptional, equals:),
        //    .textInputAutocapitalization
        struct CorpusPreview: PreviewProvider {
            static var previews: some View {
                Text("Preview")
                    .previewLayout(.sizeThatFits)
                    .previewDevice("iPhone 16")
                    .previewDisplayName("Compact")
                    .previewInterfaceOrientation(.landscapeLeft)
            }
        }

        struct CorpusAlertPayload { let detail: String }
        enum FocusField: Hashable { case search }

        struct CorpusScreen: View {
            @State private var query = ""
            @State private var showAlert = true
            @FocusState private var isSearchFocused: Bool
            @FocusState private var activeField: FocusField?
            let payload: CorpusAlertPayload? = CorpusAlertPayload(detail: "Network offline")

            var body: some View {
                NavigationView {
                    List {
                        TextField("Filter", text: $query)
                            .textInputAutocapitalization(.never)
                            .focused($isSearchFocused, equals: true)
                            .focused($activeField, equals: .search)
                            .foregroundStyle(AnyShapeStyle(.tint))
                        Image(systemName: "cart")
                            .symbolVariant(.fill)
                    }
                    .listStyle(.insetGrouped)
                    .scenePadding()
                    .scenePadding(.minimum, edges: .horizontal)
                    .navigationBarTitle("Items", displayMode: .inline)
                    .navigationBarTitleDisplayMode(.large)
                    .navigationBarItems(leading: Text("Edit"), trailing: Button("Add") {})
                    .toolbar(.hidden, for: .tabBar, .navigationBar)
                    .toolbar {
                        ToolbarItem(placement: .keyboard) {
                            Button("Done") {}
                        }
                    }
                    .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Find items"))
                    .alert("Error", isPresented: $showAlert, presenting: payload) { item in
                        Button("OK") { _ = item.detail }
                    } message: { item in
                        Text(item.detail)
                    }
                }
                .navigationViewStyle(.stack)
            }
        }

        let corpusBackend = MockBackend(autoFlush: true)
        let corpusReconciler = Reconciler(backend: corpusBackend)
        corpusReconciler.mount(CorpusScreen())
        #expect(corpusBackend.widgets.values.contains { $0.descriptor.kind == .alert && $0.descriptor.properties.alertMessage == "Network offline" })
        #expect(corpusBackend.widgets.values.contains { $0.descriptor.properties.placeholder == "Find items" })
        _ = CorpusPreview.previews
    }

    @Test("Reactive App hosting (strata-637.16): @State, @StateObject, and cross-view @AppStorage on App re-render the mounted scene")
    func reactiveAppSceneHosting() {
        enum LayoutMode: String { case twoColumn, threeColumn }

        final class AppSessionModel: TepCore.ObservableObject {
            @TepCore.Published var banner = "Initial"
        }

        struct SettingsChildView: View {
            @AppStorage("app.layout.mode") var mode: LayoutMode?
            @Binding var counter: Int
            let onBumpBanner: @MainActor () -> Void

            var body: some View {
                VStack {
                    Button("Use Three Columns") { mode = .threeColumn }
                    Button("Increment Counter") { counter += 1 }
                    Button("Update Banner") { onBumpBanner() }
                }
            }
        }

        struct ReactiveSampleApp: App {
            @AppStorage("app.layout.mode") var mode: LayoutMode?
            @State var counter = 0
            @StateObject var session = AppSessionModel()

            var body: some Scene {
                WindowGroup {
                    VStack {
                        Text(mode == .threeColumn ? "ThreeColumnView" : "TwoColumnView")
                        Text("Count: \(counter)")
                        Text("Banner: \(session.banner)")
                        SettingsChildView(counter: $counter) {
                            session.banner = "Updated"
                        }
                    }
                }
            }
        }

        let store = InMemoryPreferencesStore()
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.rootEnvironment.preferencesStore = store
        reconciler.mount(app: ReactiveSampleApp())

        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "TwoColumnView" })
        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "Count: 0" })
        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "Banner: Initial" })

        // 1. Child writes shared @AppStorage key -> App re-evaluates body and swaps layout view
        if let btn = backend.widgets.values.first(where: { $0.descriptor.properties.title == "Use Three Columns" }) {
            backend.tap(btn.handle)
        }
        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "ThreeColumnView" })

        // 2. Child mutates @Binding to App's @State -> App persists & re-renders
        if let btn = backend.widgets.values.first(where: { $0.descriptor.properties.title == "Increment Counter" }) {
            backend.tap(btn.handle)
        }
        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "Count: 1" })

        // 3. @StateObject @Published update on App -> App persists same instance & re-renders
        if let btn = backend.widgets.values.first(where: { $0.descriptor.properties.title == "Update Banner" }) {
            backend.tap(btn.handle)
        }
        reconciler.flushIfNeeded()
        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "Banner: Updated" })
        // Layout & counter state remained intact across all three App-level mutations
        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "ThreeColumnView" })
        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "Count: 1" })
    }

    @Test("App.main() and TepAppLauncher register and boot SwiftUI App entry points (strata-7f4.1)")
    func appMainAndLauncherBoot() {
        defer { TepAppLauncher.reset() }

        struct LaunchableSampleApp: App {
            @State var title = "Booted App"
            var body: some Scene {
                WindowGroup {
                    Text(title)
                }
            }
        }

        // 1. Custom platform runner receives factory & title when App.main() is called
        var launchedTitle: String?
        var renderedTexts: [String] = []
        TepAppLauncher.runner = { factory, title in
            launchedTitle = title
            let backend = MockBackend(autoFlush: true)
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(factory())
            renderedTexts = backend.widgets.values.compactMap { $0.descriptor.properties.text }
        }

        LaunchableSampleApp.main()
        #expect(launchedTitle == "LaunchableSampleApp")
        #expect(renderedTexts.contains("Booted App"))
        #expect(TepAppLauncher.registeredAppFactory != nil)

        // 2. Headless default fallback (runner == nil) still mounts cleanly without crashing
        TepAppLauncher.reset()
        LaunchableSampleApp.main()
        #expect(TepAppLauncher.registeredAppTitle == "LaunchableSampleApp")
    }

    @Test("UIKit compatibility shims on non-UIKit targets: UIDevice, UIColor semantic colors, Color(.label), UIScreen, UIApplication (strata-7f4.5)")
    func uikitCompatibilityShims() {
        #if !canImport(UIKit)
        #expect(UIDevice.current.userInterfaceIdiom == .mac)
        #expect(UIScreen.main.scale > 0)

        let labelColor = Color(.label)
        let bgColor = Color(.systemBackground)
        let secondaryBg = Color(.secondarySystemBackground)
        let blueColor = Color(uiColor: .systemBlue)
        let faded = Color(UIColor.systemRed.withAlphaComponent(0.4))

        #expect(labelColor.value == .primary)
        #expect(bgColor.value.red == 1.0)
        #expect(secondaryBg.value.blue > 0.9)
        #expect(blueColor.value == .blue)
        #expect(abs(faded.value.opacity - 0.4) < 0.001)

        var openedURL: URL?
        UIApplication.shared.urlOpener = { url in
            openedURL = url
            return true
        }
        defer { UIApplication.shared.urlOpener = nil }

        var callbackResult = false
        let sampleURL = URL(string: "https://tepui.dev")!
        UIApplication.shared.open(sampleURL) { ok in
            callbackResult = ok
        }
        #expect(openedURL == sampleURL)
        #expect(callbackResult == true)
        #endif
    }

    @Test("Chart descriptors and user activities written for Apple compile and keep their contents on every platform")
    func appleAccessibilityAndActivitySurface() {
        let points = [
            AXDataPoint(x: "North", y: 4.5, additionalValues: [], label: "n = 12"),
            AXDataPoint(x: "South", y: 2.0),
        ]
        let series = AXDataSeriesDescriptor(name: "Rainfall", isContinuous: false, dataPoints: points)
        let xAxis: any AXDataAxisDescriptor = AXCategoricalDataAxisDescriptor(title: "Group", categoryOrder: ["North", "South"])
        let yAxis = AXNumericDataAxisDescriptor(title: "Level", range: 0...10, gridlinePositions: [5]) { "\($0) units" }
        let chart = AXChartDescriptor(title: "Levels", summary: "Two groups", xAxis: xAxis, yAxis: yAxis,
                                      additionalAxes: [], series: [series])
        #expect(chart.title == "Levels" && chart.summary == "Two groups")
        #expect(chart.xAxis.title == "Group")
        #expect(chart.yAxis?.valueDescriptionProvider(2) == "2.0 units")
        #expect(chart.series.first?.dataPoints.first?.label == "n = 12")
        #if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
        #expect(chart.series.first?.dataPoints.first?.xValue.category == "North")
        #expect(chart.series.first?.dataPoints.first?.yValue?.number == 4.5)
        #expect(AXDataPoint(x: 3.0).xValue.number == 3.0)
        #else
        _ = AXDataPoint(x: 3.0)
        #endif

        let activity = NSUserActivity(activityType: "dev.tepui.test.activity")
        activity.title = "Item"
        #expect(activity.activityType == "dev.tepui.test.activity" && activity.title == "Item")
    }

    #if !canImport(Darwin)
    @Test("Accessibility announcements reach the backend's post hook off Apple")
    @MainActor
    func accessibilityAnnouncementPosts() {
        var posted: [(UIAccessibility.Notification, String?)] = []
        let previous = UIAccessibility.onPost
        UIAccessibility.onPost = { notification, argument in posted.append((notification, argument as? String)) }
        defer { UIAccessibility.onPost = previous }
        AccessibilityNotification.Announcement("Loaded 3 items").post()
        AccessibilityNotification.LayoutChanged().post()
        #expect(posted.count == 2)
        #expect(posted.first?.0 == .announcement && posted.first?.1 == "Loaded 3 items")
        #expect(posted.last?.0 == .layoutChanged)
    }
    #endif

    @Test("List takes a range, with and without selection")
    @MainActor
    func listOfRange() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            List(0..<3) { Text(verbatim: "plain \($0)") }
            List(0..<3, selection: .constant(Int?.some(1))) { Text(verbatim: "one \($0)") }
            List(0..<3, selection: .constant(Set([1]))) { Text(verbatim: "many \($0)") }
        })
        for name in ["plain", "one", "many"] {
            #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "\(name) 2" }).count == 1)
        }
        withExtendedLifetime(reconciler) {}
    }
}
