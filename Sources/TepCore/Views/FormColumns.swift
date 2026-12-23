// `.formStyle(.columns)`: labels in one column, controls in the next, without cards or scrolling.

private struct FormStyleKey: EnvironmentKey {
    static var defaultValue: FormStyleDescriptor { .automatic }
}

private struct IsFormRowKey: EnvironmentKey {
    static var defaultValue: Bool { false }
}

extension EnvironmentValues {
    var formStyle: FormStyleDescriptor {
        get { self[FormStyleKey.self] }
        set { self[FormStyleKey.self] = newValue }
    }

    /// Whether the next view that shows something is a row of a form with columns.
    var isFormRow: Bool {
        get { self[IsFormRowKey.self] }
        set { self[IsFormRowKey.self] = newValue }
    }
}

/// A view that is one row of a form with columns, and not a wrapper around rows.
@MainActor
protocol _FormRow {
    /// What goes before it. Without one, it is only in the column of the controls.
    var formLabel: String? { get }
    /// Itself, not showing that label.
    var withoutFormLabel: Self { get }
}

extension _FormRow {
    var formLabel: String? { nil }
    var withoutFormLabel: Self { self }
}

/// The two cells of a row. `modifiers` are those of the control.
struct _FormColumnsRow: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let label: AnyView
    let control: AnyView
    var modifiers = ModifierContext()

    private struct Control: _BuiltinView {
        typealias Body = Never
        var body: Never { fatalError() }
        let content: AnyView
        let modifiers: ModifierContext

        func _reconcile(
            into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers outer: ModifierContext
        ) {
            let id = node.identity.appending(.slot(0))
            let child = reconciler.reconcile(
                view: content, existing: node.childrenByIdentity[id], identity: id,
                environment: environment, modifiers: modifiers, parent: node
            )
            reconciler.replaceChildren(of: node, with: [child])
        }
    }

    func _reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers outer: ModifierContext
    ) {
        var environment = environment
        environment.isFormRow = false
        let id = node.identity.appending(.slot(90))
        let row = GridRow {
            label.gridColumnAlignment(.trailing)
            Control(content: control, modifiers: modifiers)
        }
        let child = reconciler.reconcile(
            view: row, existing: node.childrenByIdentity[id], identity: id,
            environment: environment, modifiers: ModifierContext(), parent: node
        )
        reconciler.replaceChildren(of: node, with: [child])
    }
}

/// `LabeledContent`: a row of two cells in a form with columns, and otherwise a line with room between.
struct _LabeledContentBody<LabelView: View, Content: View>: View {
    let label: LabelView
    let content: Content
    @Environment(\.isFormRow) private var isFormRow
    @Environment(\.labeledContentStyle) private var style

    @ViewBuilder var body: some View {
        if let style {
            // A `LabeledContent` in the style is a plain one.
            style.makeBody(.init(label: .init(view: AnyView(label)), content: .init(view: AnyView(content))))
                .environment(\.labeledContentStyle, nil)
        } else if isFormRow {
            _FormColumnsRow(label: AnyView(label), control: AnyView(content))
        } else {
            HStack(spacing: 8) {
                label
                Spacer()
                content
            }
        }
    }
}

extension _FormRow where Self: View {
    func formRow(_ modifiers: ModifierContext) -> _FormColumnsRow {
        var modifiers = modifiers
        guard let formLabel, !formLabel.isEmpty, modifiers.labelsHidden != true else {
            return _FormColumnsRow(label: AnyView(Text(verbatim: "")), control: AnyView(self), modifiers: modifiers)
        }
        modifiers.labelsHidden = true // it still names the control for assistive technologies
        if modifiers.accessibilityLabel == nil { modifiers.accessibilityLabel = formLabel }
        let label = Text(verbatim: formLabel).accessibilityHidden(true)
        return _FormColumnsRow(label: AnyView(label), control: AnyView(withoutFormLabel), modifiers: modifiers)
    }
}

extension TextField: _FormRow {
    var formLabel: String? { promptTitle ?? placeholder }
    var withoutFormLabel: TextField {
        var field = self
        if promptTitle == nil { field.placeholder = "" }
        return field
    }
}

extension SecureField: _FormRow {
    var formLabel: String? { promptTitle ?? placeholder }
    var withoutFormLabel: SecureField {
        var field = self
        if promptTitle == nil { field.placeholder = "" }
        return field
    }
}

extension Picker: _FormRow { var formLabel: String? { title } }
extension DatePicker: _FormRow { var formLabel: String? { title } }
extension ColorPicker: _FormRow { var formLabel: String? { title } }

// These keep their labels, next to the control or in it.
extension Toggle: _FormRow {}
extension Stepper: _FormRow {}
extension Slider: _FormRow {}
extension Button: _FormRow {}
extension Text: _FormRow {}
extension Label: _FormRow {}
extension HStack: _FormRow {}
extension VStack: _FormRow {}
extension ZStack: _FormRow {}
extension Image: _FormRow {}

public extension View {
    /// `.columns` puts the labels of the controls in a column before them. Forms are grouped otherwise.
    nonisolated func formStyle(_ style: FormStyleDescriptor) -> some View {
        transformEnvironment(\.formStyle) { $0 = style }
    }
}
