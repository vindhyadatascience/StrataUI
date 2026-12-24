import Foundation
import Testing
@testable import TepCore

private struct TestNilPrefKey: PreferenceKey {
    typealias Value = String?
    static func reduce(value: inout String?, nextValue: () -> String?) {
        value = value ?? nextValue()
    }
}

private struct TestCustomTransactionKey: TransactionKey {
    static let defaultValue: Int = 7
}

private extension Transaction {
    var testCustomValue: Int {
        get { self[TestCustomTransactionKey.self] }
        set { self[TestCustomTransactionKey.self] = newValue }
    }
}

private struct TestBadgeTagKey: ContainerValueKey {
    static let defaultValue: String = "default"
}

private extension ContainerValues {
    var testBadgeTag: String {
        get { self[TestBadgeTagKey.self] }
        set { self[TestBadgeTagKey.self] = newValue }
    }
}

#if TEPUI_PREVIEW_MACROS
private extension EnvironmentValues {
    @Entry var pass9ExplicitCount: Int = 42
    @Entry var pass9InferredTitle = "TepUI"
    @Entry var pass9OptionalNote: String?
}

private extension Transaction {
    @Entry var pass9TxFlag: Bool = false
}

private extension ContainerValues {
    @Entry var pass9CardPinned: Bool = false
    @Entry var pass9CardAccent: Color?
}
#endif

@Suite("SwiftUI Drop-In Pass 9: @Entry, Custom Containers, Chained Shapes & Accessibility")
struct SwiftUIDropInPass9Tests {

    @Test("Optional: View renders wrapped view when non-nil and empty when nil")
    @MainActor
    func optionalViewConformsToView() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        let present: Text? = Text("Hello Optional")
        reconciler.mount(present)
        #expect(backend.widgets.values.contains { $0.descriptor.kind == .text && $0.descriptor.properties.text == "Hello Optional" })

        let absent: Text? = nil
        reconciler.mount(absent)
        #expect(!backend.widgets.values.contains { $0.descriptor.kind == .text && $0.descriptor.properties.text == "Hello Optional" })

        struct ToggleOptionalView: View {
            @State var visible = true
            var optionalText: Text? { visible ? Text("Banner Live") : nil }
            var body: some View {
                VStack {
                    Button("Toggle") { visible.toggle() }
                    optionalText.padding(8)
                }
            }
        }

        reconciler.mount(ToggleOptionalView())
        #expect(backend.widgets.values.contains { $0.descriptor.kind == .text && $0.descriptor.properties.text == "Banner Live" })

        let toggleBtn = backend.widgets.values.first { $0.descriptor.kind == .button }!
        backend.tap(toggleBtn.handle)
        #expect(!backend.widgets.values.contains { $0.descriptor.kind == .text && $0.descriptor.properties.text == "Banner Live" })

        backend.tap(toggleBtn.handle)
        #expect(backend.widgets.values.contains { $0.descriptor.kind == .text && $0.descriptor.properties.text == "Banner Live" })
    }

    @Test("FilledShapeView.stroke and StrokedShapeView.fill emit both fill and stroke properties")
    @MainActor
    func chainedShapeFillAndStroke() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(VStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.blue)
                .stroke(Color.white, lineWidth: 2)
            Circle()
                .stroke(Color.red, lineWidth: 3)
                .fill(Color.yellow)
        })

        let shapes = backend.widgets.values.filter { $0.descriptor.kind == .shape }
        #expect(shapes.count == 2)

        let rounded = shapes.first { $0.descriptor.properties.shapeKind == "roundedRectangle" }
        #expect(rounded?.descriptor.properties.color == Color.blue.value)
        #expect(rounded?.descriptor.properties.strokeColor == Color.white.value)
        #expect(rounded?.descriptor.properties.strokeWidth == 2)
        #expect(rounded?.descriptor.properties.cornerRadius == 12)

        let circle = shapes.first { $0.descriptor.properties.shapeKind == "circle" }
        #expect(circle?.descriptor.properties.color == Color.yellow.value)
        #expect(circle?.descriptor.properties.strokeColor == Color.red.value)
        #expect(circle?.descriptor.properties.strokeWidth == 3)
    }

    @Test("A label makes an image one that screen readers read, unless the app hides it")
    @MainActor
    func labeledImages() {
        let backend = MockBackend()
        Reconciler(backend: backend).mount(VStack {
            Image(decorative: "plain")
            Image(decorative: "named").accessibilityLabel("A tree")
            Image(decorative: "hidden").accessibilityLabel("A bush").accessibilityHidden(true)
        })
        let images = backend.findWidgets { $0.descriptor.kind == .image }
            .sorted { $0.handle.rawValue < $1.handle.rawValue }
            .map { $0.descriptor.properties.accessibilityHidden == true }
        #expect(images == [true, false, true])
    }

    @Test("View.lineSpacing, classic accessibility aliases, Image label/decorative, and Text(AttributedString)")
    @MainActor
    func textLineSpacingImageAccessibilityAndClassicAliases() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        let attributed = AttributedString("Attributed Hello")

        reconciler.mount(VStack {
            Text(attributed)
                .lineSpacing(6)
                .accessibility(identifier: "hero-title")
                .accessibility(label: Text("Hero Heading"))
                .accessibility(hint: Text("Double tap to inspect"))
                .accessibility(value: Text("Active"))
                .edgesIgnoringSafeArea(.all)
                .colorScheme(.dark)
                .animation(.easeInOut)

            Image("logo", label: Text("App Logo"))
            Image(decorative: "bg-pattern")
        })

        let textWidget = backend.widgets.values.first {
            $0.descriptor.kind == .text && $0.descriptor.properties.text == "Attributed Hello"
        }
        #expect(textWidget?.descriptor.properties.lineSpacing == 6)
        #expect(textWidget?.descriptor.properties.accessibilityIdentifier == "hero-title")
        #expect(textWidget?.descriptor.properties.accessibilityLabel == "Hero Heading")
        #expect(textWidget?.descriptor.properties.accessibilityHint == "Double tap to inspect")
        #expect(textWidget?.descriptor.properties.accessibilityValue == "Active")

        let labeledImage = backend.widgets.values.first {
            $0.descriptor.kind == .image && $0.descriptor.properties.accessibilityLabel == "App Logo"
        }
        #expect(labeledImage != nil)
        #expect(labeledImage?.descriptor.properties.accessibilityHidden != true)

        let decorativeImage = backend.widgets.values.first {
            $0.descriptor.kind == .image && $0.descriptor.properties.accessibilityHidden == true
        }
        #expect(decorativeImage != nil)
    }

    @Test("ColorScheme.allCases, Color(.sRGB, ...), Color.mix, InsettableShape, ShadowStyle, PreferenceKey nil default, TransactionKey, and Alignment baselines")
    func coreValueTypesAndHelpers() {
        #expect(ColorScheme.allCases == [.light, .dark])
        #expect(TestNilPrefKey.defaultValue == nil)

        var tx = Transaction()
        #expect(tx.testCustomValue == 7)
        tx.testCustomValue = 99
        #expect(tx.testCustomValue == 99)

        let srgb = Color(.sRGB, red: 0.2, green: 0.4, blue: 0.6, opacity: 0.8)
        #expect(abs(srgb.value.red - 0.2) < 0.001)
        #expect(abs(srgb.value.opacity - 0.8) < 0.001)

        let mixed = Color(red: 0, green: 0, blue: 0, opacity: 1)
            .mix(with: Color(red: 1, green: 0.5, blue: 0, opacity: 1), by: 0.5)
        #expect(abs(mixed.value.red - 0.5) < 0.001)
        #expect(abs(mixed.value.green - 0.25) < 0.001)

        let insetRect = RoundedRectangle(cornerRadius: 12).inset(by: 2)
        #expect(insetRect.shape.cornerRadius == 10)

        let shadowedStyle = Color.white.shadow(.drop(color: .black, radius: 4, x: 0, y: 2))
        #expect(shadowedStyle.resolvedColorValue == Color.white.value)
        let innerStyle = Color.orange.shadow(.inner(radius: 3))
        #expect(innerStyle.resolvedColorValue == Color.orange.value)

        #expect(Alignment.leadingFirstTextBaseline.horizontal == .leading)
        #expect(Alignment.trailingLastTextBaseline.horizontal == .trailing)
        let contentType: UITextContentType = .emailAddress
        #expect(contentType == .emailAddress)
    }

    @Test("iOS 18 Custom Container Views extract subviews, sections, and ContainerValues at runtime")
    @MainActor
    func customContainerViewsExtractSubviewsSectionsAndContainerValues() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        var seenTags: [String] = []
        var seenSectionCount = 0
        var seenHeaderCount = 0

        let board = VStack {
            Group(sections: TupleView(
                Section("Favorites") {
                    Text("Alpha").containerValue(\.testBadgeTag, "gold")
                    Text("Beta").containerValue(\.testBadgeTag, "silver")
                },
                Section {
                    ForEach(0..<2) { idx in
                        Text("Item \(idx)")
                    }
                }
            )) { sections in
                let _ = {
                    seenSectionCount = sections.count
                    seenHeaderCount = sections.first?.header.count ?? 0
                    seenTags = sections.flatMap { $0.content.map { $0.containerValues.testBadgeTag } }
                }()
                ForEach(sections) { section in
                    VStack {
                        section.header
                        ForEach(section.content) { subview in
                            subview
                        }
                    }
                }
            }
        }

        reconciler.mount(board)

        #expect(seenSectionCount == 2)
        #expect(seenHeaderCount == 1)
        #expect(seenTags == ["gold", "silver", "default", "default"])
        let texts = Set(backend.widgets.values.compactMap {
            $0.descriptor.kind == .text ? $0.descriptor.properties.text : nil
        })
        #expect(texts.contains("Favorites"))
        #expect(texts.contains("Alpha"))
        #expect(texts.contains("Beta"))
        #expect(texts.contains("Item 0"))
        #expect(texts.contains("Item 1"))
    }

    @Test("Modern mobile/accessibility modifiers type-check and preserve view content")
    @MainActor
    func modernMobileAndAccessibilityModifiers() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        struct SampleView: View {
            @Namespace var ns
            @AccessibilityFocusState var isFocused: Bool
            @AccessibilityFocusState(for: .switchControl) var selectedID: Int?

            var body: some View {
                Text("Accessible Card")
                    .accessibilityLabeledPair(role: .label, id: "card", in: ns)
                    .accessibilityRepresentation { Text("Alt") }
                    .accessibilityChildren { Text("Child") }
                    .accessibilityLinkedGroup(id: "grp", in: ns)
                    .accessibilityCustomContent("Color", "Blue", importance: .high)
                    .accessibilityIgnoresInvertColors()
                    .accessibilityFocused($isFocused)
                    .accessibilityFocused($selectedID, equals: 1)
                    .accessibilityHeading(.h2)
                    .accessibilityTextContentType(.sourceCode)
                    .speechSpellsOutCharacters()
                    .speechAdjustedPitch(0.5)
                    .speechAlwaysIncludesPunctuation()
                    .speechAnnouncementsQueued(true)
                    .backgroundExtensionEffect()
                    .scrollEdgeEffectStyle(.soft, for: .top)
                    .toolbar(removing: .title)
                    .toolbarRole(.editor)
                    .containerRelativeFrame(.vertical) { len, _ in len * 0.5 }
                    .matchedTransitionSource(id: "card", in: ns)
                    .navigationTransition(.zoom(sourceID: "card", in: ns))
            }
        }

        reconciler.mount(SampleView())
        #expect(backend.widgets.values.contains { $0.descriptor.kind == .text && $0.descriptor.properties.text == "Accessible Card" })
    }

    #if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
    @Test("Non-Apple String(localized:) supports string literals and interpolation")
    func nonAppleLocalizedString() {
        let simple = String(localized: "Welcome")
        #expect(simple == "Welcome")
        let count = 3
        let interpolated = String(localized: "Found \(count) items")
        #expect(interpolated == "Found 3 items")
    }
    #endif

    #if TEPUI_PREVIEW_MACROS
    @Test("@Entry macro synthesizes working EnvironmentValues, Transaction, and ContainerValues keys")
    func entryMacroRuntimeRoundTrip() {
        var env = EnvironmentValues()
        #expect(env.pass9ExplicitCount == 42)
        #expect(env.pass9InferredTitle == "TepUI")
        #expect(env.pass9OptionalNote == nil)

        env.pass9ExplicitCount = 100
        env.pass9InferredTitle = "Updated"
        env.pass9OptionalNote = "Ready"
        #expect(env.pass9ExplicitCount == 100)
        #expect(env.pass9InferredTitle == "Updated")
        #expect(env.pass9OptionalNote == "Ready")

        var tx = Transaction()
        #expect(tx.pass9TxFlag == false)
        tx.pass9TxFlag = true
        #expect(tx.pass9TxFlag == true)

        var cv = ContainerValues()
        #expect(cv.pass9CardPinned == false)
        #expect(cv.pass9CardAccent == nil)
        cv.pass9CardPinned = true
        cv.pass9CardAccent = .orange
        #expect(cv.pass9CardPinned == true)
        #expect(cv.pass9CardAccent == .orange)
    }
    #endif

    @Test("iOS 18 Tab, TabRole.search, TabSection, Button(role: .close/.confirm), and ToolbarSpacer work at runtime")
    @MainActor
    func modernTabsButtonRolesAndToolbarSpacer() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        var closed = false
        var confirmed = false

        reconciler.mount(VStack {
            TabView {
                Tab("Wishlist", systemImage: "rainbow") {
                    Text("Wishlist Content")
                }
                .badge(3)
                TabSection("More") {
                    Tab("Goals", systemImage: "star") {
                        Text("Goals Content")
                    }
                    Tab(role: .search) {
                        Text("Search Content")
                    }
                }
            }

            Button(role: .close) { closed = true }
            Button(role: .confirm) { confirmed = true }
            ToolbarSpacer(.flexible)
        })

        let tabWidget = backend.widgets.values.first { $0.descriptor.kind == .tabView }
        #expect(tabWidget != nil)
        #expect(tabWidget?.descriptor.properties.options == ["Wishlist", "Goals", "Search"])
        #expect(tabWidget?.descriptor.properties.tabIcons == ["rainbow", "star", "magnifyingglass"])
        #expect(tabWidget?.descriptor.properties.tabBadges == ["3", "", ""])

        let closeButton = backend.widgets.values.first {
            $0.descriptor.kind == .button && $0.descriptor.properties.title == "Close"
        }
        let confirmButton = backend.widgets.values.first {
            $0.descriptor.kind == .button && $0.descriptor.properties.title == "Confirm"
        }
        #expect(closeButton?.descriptor.properties.systemImage == "xmark")
        #expect(confirmButton?.descriptor.properties.systemImage == "checkmark")
        if let closeButton { backend.tap(closeButton.handle) }
        if let confirmButton { backend.tap(confirmButton.handle) }
        #expect(closed == true)
        #expect(confirmed == true)
    }

    @Test("Custom Shape default body, scoped animation, MeshGradient, ScrollTransition, PickerStyle structs, ShareLink preview, and search environment work")
    @MainActor
    func customShapeMeshGradientScrollTransitionAndSearchEnvironment() {
        struct ProgressBarShape: Shape, Animatable {
            var progress: Double
            nonisolated func path(in rect: CGRect) -> Path {
                var p = Path()
                p.addRoundedRect(
                    in: CGRect(x: rect.minX, y: rect.minY, width: rect.width * progress, height: rect.height),
                    cornerSize: CGSize(width: 4, height: 4),
                    style: .circular
                )
                return p
            }
        }

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        var presented = true
        let binding = Binding(get: { presented }, set: { presented = $0 })
        var picked = 0
        let pickBinding = Binding(get: { picked }, set: { picked = $0 })

        reconciler.mount(VStack {
            ProgressBarShape(progress: 0.5)
                .fill(Color.blue)
                .animation(.snappy) { content in
                    content.opacity(0.9)
                }

            MeshGradient(
                width: 2,
                height: 2,
                points: [SIMD2(0, 0), SIMD2(1, 0), SIMD2(0, 1), SIMD2(1, 1)],
                colors: [.blue, .purple, .orange, .pink]
            )
            .mask { RoundedRectangle(cornerRadius: 8) }

            Text(LocalizedStringKey("Details"), comment: "Section heading")
                .font(.footnote.smallCaps().width(.condensed))
                .fontWidth(.expanded)
                .accessibilityLabel(Text("Details Label"))
                .accessibilityHint(Text("Details Hint"))
                .accessibilityValue(Text("Ready"))
                .contentTransition(.symbolEffect)
                .transition(.asymmetric(insertion: AnyTransition(.symbolEffect(.drawOn)), removal: .opacity))
                .draggable(42)
                .visualEffect { content, _ in content.opacity(1.0) }
                .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                    content
                        .scaleEffect(1.0 - 0.1 * abs(phase.value))
                        .rotation3DEffect(.degrees(15 * phase.value), axis: (0, 1, 0))
                }
                .scrollTargetLayout()
                .scrollTargetBehavior(.viewAligned)
                .scrollClipDisabled()
                .toolbarVisibility(.visible, for: .automatic)
                .confirmationDialog("Delete?", isPresented: binding, presenting: "Item A") { item in
                    Button("Delete \(item)", role: .destructive) {}
                } message: { item in
                    Text("Remove \(item)?")
                }

            Picker("Mode", selection: pickBinding) {
                Text("One").tag(0)
                Text("Two").tag(1)
            }
            .pickerStyle(SegmentedPickerStyle())

            ShareLink(item: "https://example.com", preview: SharePreview("Example Link", icon: Image(systemName: "link")))
        })

        let textWidget = backend.widgets.values.first {
            $0.descriptor.kind == .text && $0.descriptor.properties.text == "Details"
        }
        #expect(textWidget?.descriptor.properties.accessibilityLabel == "Details Label")
        #expect(textWidget?.descriptor.properties.accessibilityHint == "Details Hint")
        #expect(textWidget?.descriptor.properties.accessibilityValue == "Ready")
        #expect(textWidget?.descriptor.properties.dragPayload == "42")

        let pickerWidget = backend.widgets.values.first { $0.descriptor.kind == .picker }
        #expect(pickerWidget?.descriptor.properties.pickerStyleName == "segmented")

        let shareWidget = backend.widgets.values.first {
            $0.descriptor.kind == .button && $0.descriptor.properties.title == "Example Link"
        }
        #expect(shareWidget?.descriptor.properties.systemImage == "square.and.arrow.up")

        var env = EnvironmentValues()
        #expect(env.isSearching == false)
        env.isSearching = true
        #expect(env.isSearching == true)
        var dismissed = false
        env.dismissSearch = DismissSearchAction { dismissed = true }
        env.dismissSearch()
        #expect(dismissed == true)
    }

    @Test("Live .searchable drives @Environment(\\.isSearching) and @Environment(\\.dismissSearch)")
    @MainActor
    func searchableDrivesIsSearchingAndDismissSearch() {
        struct SearchChildView: View {
            @Environment(\.isSearching) var isSearching
            @Environment(\.dismissSearch) var dismissSearch

            var body: some View {
                VStack {
                    Text(isSearching ? "Searching Active" : "Idle")
                    Button("Clear Search") {
                        dismissSearch()
                    }
                }
            }
        }

        struct SearchHostView: View {
            @State var query = ""
            var body: some View {
                SearchChildView()
                    .searchable(text: $query, prompt: "Filter")
            }
        }

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(SearchHostView())

        #expect(backend.widgets.values.contains { $0.descriptor.kind == .text && $0.descriptor.properties.text == "Idle" })

        let searchBar = backend.widgets.values.first { $0.descriptor.kind == .searchBar }!
        backend.enterText(searchBar.handle, text: "swift")
        #expect(backend.widgets.values.contains { $0.descriptor.kind == .text && $0.descriptor.properties.text == "Searching Active" })

        let clearButton = backend.widgets.values.first {
            $0.descriptor.kind == .button && $0.descriptor.properties.title == "Clear Search"
        }!
        backend.tap(clearButton.handle)
        #expect(backend.widgets.values.contains { $0.descriptor.kind == .text && $0.descriptor.properties.text == "Idle" })
    }

    #if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
    @Test("Non-Apple LocalizedStringResource works with Text, Label, Button, and String(localized:)")
    @MainActor
    func nonAppleLocalizedStringResource() {
        let resource: LocalizedStringResource = "Explore Peaks"
        #expect(String(localized: resource) == "Explore Peaks")
        let label = Label(resource, systemImage: "mountain.2")
        #expect(label.title == "Explore Peaks")
        let text = Text(resource)
        #expect(text.content == "Explore Peaks")
    }
    #endif

    @Test("withAnimation completion, Spring, PhaseAnimator, and KeyframeAnimator compile and render")
    @MainActor
    func modernAnimationCompletionPhaseAndKeyframeAnimators() {
        struct MotionValues {
            var scale = 1.0
            var offsetY = 0.0
            var angle = Angle.zero
        }

        var bodyAnimation: Animation?
        var completed = false
        withAnimation(.bouncy(duration: 0.4, extraBounce: 0.1), completionCriteria: .logicallyComplete) {
            bodyAnimation = TepAnimationContext.shared.currentAnimation
        } completion: {
            completed = true
        }
        #expect(bodyAnimation == .bouncy(duration: 0.4, extraBounce: 0.1))
        #expect(!completed, "it runs when the animation is over (AnimationEngineTests)")

        let springAnim = Animation.spring(.bouncy(duration: 0.6, extraBounce: 0.1), blendDuration: 0.05)
        #expect(springAnim.name.hasPrefix("spring("))
        let responseSpring = Spring(response: 0.4, dampingRatio: 0.75)
        #expect(abs(responseSpring.duration - 0.4) < 0.001)
        #expect(abs(responseSpring.bounce - 0.25) < 0.001)

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        let trigger = 1

        reconciler.mount(VStack {
            PhaseAnimator([false, true], trigger: trigger) { active in
                Text(active ? "Active" : "Initial Phase")
            } animation: { active in
                active ? .bouncy : .smooth
            }

            Text("Phased Badge")
                .phaseAnimator([0, 1, 2], trigger: trigger) { content, phase in
                    content.offset(y: Double(phase) * -10)
                } animation: { _ in .snappy }

            Text("Keyframed Badge")
                .keyframeAnimator(initialValue: MotionValues(), trigger: trigger) { content, value in
                    content
                        .rotationEffect(value.angle)
                        .scaleEffect(value.scale)
                        .offset(y: value.offsetY)
                } keyframes: { _ in
                    KeyframeTrack(\.scale) {
                        MoveKeyframe(0.8)
                        LinearKeyframe(1.0, duration: 0.2)
                        SpringKeyframe(1.2, duration: 0.4, spring: .bouncy)
                    }
                    KeyframeTrack(\.offsetY) {
                        CubicKeyframe(-20.0, duration: 0.3)
                        CubicKeyframe(0.0, duration: 0.3)
                    }
                    KeyframeTrack(\.angle) {
                        CubicKeyframe(.zero, duration: 0.2)
                        CubicKeyframe(.degrees(12), duration: 0.2)
                    }
                }
        })

        let texts = Set(backend.widgets.values.compactMap {
            $0.descriptor.kind == .text ? $0.descriptor.properties.text : nil
        })
        #expect(texts.contains("Initial Phase"))
        #expect(texts.contains("Phased Badge"))
        #expect(texts.contains("Keyframed Badge"))
    }

    @Test("UnevenRoundedRectangle, AngularGradient, ControlGroup, presentation/search behaviors, and window/refresh actions")
    @MainActor
    func unevenRoundedRectangleAngularGradientControlGroupAndActions() async {
        let uneven = UnevenRoundedRectangle(
            topLeadingRadius: 16,
            bottomLeadingRadius: 4,
            bottomTrailingRadius: 8,
            topTrailingRadius: 12
        )
        #expect(uneven.shapeCornerRadius == 16)
        let insetUneven = uneven.inset(by: 4)
        #expect(insetUneven.shape.cornerRadii == RectangleCornerRadii(
            topLeading: 12,
            bottomLeading: 0,
            bottomTrailing: 4,
            topTrailing: 8
        ))

        let angular = AngularGradient(colors: [.red, .blue, .green], center: .center, startAngle: .zero, endAngle: .degrees(360))
        #expect(angular.resolvedColorValue == Color.red.value)

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(VStack {
            uneven
                .fill(Color.indigo)
                .searchPresentationToolbarBehavior(.avoidHidingContent)
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                .presentationCompactAdaptation(.sheet)
                .presentationCompactAdaptation(horizontal: .popover, vertical: .sheet)

            angular

            ControlGroup("Actions") {
                Button("Cut") {}
                Button("Copy") {}
            }
            .controlGroupStyle(.navigation)
        })

        // Corners that differ are drawn: no native box has them.
        #expect(!backend.widgets.values.contains { $0.descriptor.kind == .shape })
        #expect(backend.widgets.values.contains { $0.descriptor.kind == .canvas && !($0.descriptor.properties.canvasCommands ?? []).isEmpty })

        let buttonTitles = Set(backend.widgets.values.compactMap {
            $0.descriptor.kind == .button ? $0.descriptor.properties.title : nil
        })
        #expect(buttonTitles.contains("Cut"))
        #expect(buttonTitles.contains("Copy"))

        var env = EnvironmentValues()
        var dismissedIDs: [String] = []
        env.dismissWindow = DismissWindowAction { id, _ in
            dismissedIDs.append(id ?? "current")
        }
        env.dismissWindow()
        env.dismissWindow(id: "inspector")
        #expect(dismissedIDs == ["current", "inspector"])

        actor Counter {
            var count = 0
            func increment() { count += 1 }
        }
        let counter = Counter()
        env.refresh = RefreshAction { await counter.increment() }
        await env.refresh?()
        #expect(await counter.count == 1)
    }

    @Test("TepRasterImageEncoder encodes valid RGBA8888 PNGs and Image(rgba:) diffs distinct same-size rasters")
    @MainActor
    func rasterImageEncoderAndCrossPlatformImageRGBA() {
        let width = 8
        let height = 6
        var rgbaA = Data(count: width * height * 4)
        var rgbaB = Data(count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let idx = (y * width + x) * 4
                // Top row identical white background; interior differs.
                if y == 0 {
                    rgbaA[idx] = 255; rgbaA[idx + 1] = 255; rgbaA[idx + 2] = 255; rgbaA[idx + 3] = 255
                    rgbaB[idx] = 255; rgbaB[idx + 1] = 255; rgbaB[idx + 2] = 255; rgbaB[idx + 3] = 255
                } else {
                    rgbaA[idx] = UInt8(x * 30); rgbaA[idx + 1] = 60; rgbaA[idx + 2] = 220; rgbaA[idx + 3] = 255
                    rgbaB[idx] = 220; rgbaB[idx + 1] = UInt8(y * 40); rgbaB[idx + 2] = 40; rgbaB[idx + 3] = 255
                }
            }
        }

        let pngA = TepRasterImageEncoder.encodePNG(rgba: rgbaA, width: width, height: height)
        #expect(pngA != nil)
        if let pngA {
            // PNG signature + IHDR width/height/RGBA colorType=6 + IEND marker.
            let bytes = [UInt8](pngA)
            #expect(Array(bytes.prefix(8)) == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
            #expect(Array(bytes[12..<16]) == [0x49, 0x48, 0x44, 0x52]) // IHDR
            #expect(bytes[19] == UInt8(width))
            #expect(bytes[23] == UInt8(height))
            #expect(bytes[24] == 8) // 8-bit
            #expect(bytes[25] == 6) // RGBA
            #expect(Array(bytes.suffix(8)) == [0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82]) // IEND + CRC
        }

        // Premultiplied alpha input encodes cleanly without failing.
        let premulPixel = Data([64, 32, 0, 128])
        #expect(TepRasterImageEncoder.encodePNG(rgba: premulPixel, width: 1, height: 1, premultiplied: true) != nil)
        #expect(TepRasterImageEncoder.encodePNG(rgba: Data(), width: 4, height: 4) == nil)

        // Two same-dimension rasters with identical headers must have distinct ImageSource checksums.
        let imgA = Image(rgba: rgbaA, width: width, height: height, label: Text("Plot A"))
        let imgB = Image(rgba: rgbaB, width: width, height: height, label: Text("Plot B"))
        #expect(imgA.source != imgB.source)

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            imgA.resizable()
            Image(decorativeRGBA: rgbaB, width: width, height: height)
        })

        let images = backend.widgets.values.filter { $0.descriptor.kind == .image }
        #expect(images.count == 2)
        #expect(images.allSatisfy { ($0.descriptor.properties.imageData?.count ?? 0) > 64 })
        #expect(images.contains { $0.descriptor.properties.accessibilityLabel == "Plot A" })
        #expect(images.contains { $0.descriptor.properties.accessibilityHidden == true })
    }
}
