import Testing
import StrataCore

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
}
