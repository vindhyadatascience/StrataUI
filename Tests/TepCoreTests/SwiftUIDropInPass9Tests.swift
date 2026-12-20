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
        #expect(insetRect.cornerRadius == 10)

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
}
