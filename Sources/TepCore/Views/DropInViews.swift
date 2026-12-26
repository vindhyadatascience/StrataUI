import Foundation

// Drop-in SwiftUI baseline views, controls, shapes, and containers for easing migration
// of existing SwiftUI apps to Windows (WinUI 3), Linux (GTK4 + libadwaita), and Android (Compose).

// MARK: - SecureField & TextEditor

public struct SecureField: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public internal(set) var placeholder: String
    /// The title, if a prompt is shown in its place.
    var promptTitle: String?
    private let text: Binding<String>
    var onCommit: (@MainActor () -> Void)?

    nonisolated public init(_ placeholder: String, text: Binding<String>) {
        self.placeholder = placeholder
        self.text = text
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String, text: Binding<String>, prompt: Text?) {
        self.placeholder = prompt?.content ?? title
        if prompt != nil { self.promptTitle = title }
        self.text = text
    }

    nonisolated public init(_ titleKey: LocalizedStringKey, text: Binding<String>, prompt: Text? = nil) {
        self.placeholder = prompt?.content ?? titleKey.stringValue
        if prompt != nil { self.promptTitle = titleKey.stringValue }
        self.text = text
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let split = _FieldModifiers(modifiers)
        if reconciler.showsStyled(
            on: node, environment: environment, modifiers: split.rest,
            configuration: TextField<_StyleContent>(styling: TextField(placeholder, text: text), secure: self, outer: split)
        ) { return }
        var props = WidgetProperties()
        props.placeholder = placeholder
        props.text = text.wrappedValue
        modifiers.applying(to: &props, environment: environment)
        _LabeledFields.limit(&props, of: node, in: environment)
        let binding = text
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .secureField, properties: props),
            action: environment.submitAction(after: onCommit),
            textChanged: { binding.wrappedValue = $0 },
            focusChanged: modifiers.focusChanged
        )
    }
}

public struct TextEditor: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private let text: Binding<String>
    private var selection: Binding<TextSelection?>?
    /// What it edits instead of `text`, if that has attributes.
    private var rich: RichText?

    nonisolated init(_ rich: RichText) {
        text = .constant("")
        self.rich = rich
    }

    nonisolated public init(text: Binding<String>) {
        self.text = text
    }

    nonisolated public init(text: Binding<String>, selection: Binding<TextSelection?>) {
        self.text = text
        self.selection = selection
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if reconciler.showsStyled(on: node, environment: environment, modifiers: modifiers, configuration: TextEditorStyleConfiguration()) {
            return
        }
        var props = WidgetProperties()
        if let rich {
            rich.apply(to: &props, environment)
        } else {
            props.text = text.wrappedValue
            props.textSelection = _selectionLink(selection, text: text)
        }
        modifiers.applying(to: &props, environment: environment)
        // The style of text fields isn't for editors.
        props.textFieldStyleName = environment.textEditorStyleName
        let binding = text, rich = rich
        if let finding = environment.finding {
            if environment.isFindDisabled {
                finding.finder.remove(node)
            } else {
                finding.finder.add(.init(
                    node: node,
                    text: { rich.map { String($0.text.wrappedValue.characters) } ?? binding.wrappedValue },
                    replace: { ranges, new in
                        if let rich { return rich.replace(ranges, with: new, environment) }
                        var changed = binding.wrappedValue
                        for range in ranges.reversed() {
                            let lower = String.Index(utf16Offset: range.lowerBound, in: changed)
                            changed.replaceSubrange(lower..<String.Index(utf16Offset: range.upperBound, in: changed), with: new)
                        }
                        binding.wrappedValue = changed
                    },
                    canReplace: !environment.isReplaceDisabled && environment.isEnabled))
                finding.finder.mark(&props, in: node, isActive: finding.isActive)
            }
        }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .textEditor, properties: props),
            textChanged: { text in
                if let rich { rich.edited(to: text, environment) } else { binding.wrappedValue = text }
            }
        )
    }
}

// MARK: - Stepper

public struct Stepper<LabelView: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    private let getter: @MainActor () -> Double
    private let setter: @MainActor (Double) -> Void
    public let rangeLower: Double?
    public let rangeUpper: Double?
    public let step: Double
    nonisolated(unsafe) private let customLabel: LabelView?
    var editingChanged: (@MainActor (Bool) -> Void)?
    /// What it does instead of changing a value.
    private var steps: _StepActions?

    nonisolated init(_ label: LabelView, steps: _StepActions) {
        title = ""
        getter = { 0 }
        setter = { _ in }
        rangeLower = nil
        rangeUpper = nil
        step = 1
        customLabel = label
        self.steps = steps
    }

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        value: Binding<Int>,
        in bounds: ClosedRange<Int>? = nil,
        step: Int = 1
    ) where LabelView == Text {
        self.title = title
        self.getter = { Double(value.wrappedValue) }
        self.setter = { newVal in
            var intVal = Int(newVal.rounded())
            if let bounds {
                intVal = min(max(intVal, bounds.lowerBound), bounds.upperBound)
            }
            value.wrappedValue = intVal
        }
        self.rangeLower = bounds.map { Double($0.lowerBound) }
        self.rangeUpper = bounds.map { Double($0.upperBound) }
        self.step = Double(step)
        self.customLabel = nil
    }

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        value: Binding<Double>,
        in bounds: ClosedRange<Double>? = nil,
        step: Double = 1.0
    ) where LabelView == Text {
        self.title = title
        self.getter = { value.wrappedValue }
        self.setter = { newVal in
            var clamped = newVal
            if let bounds {
                clamped = min(max(clamped, bounds.lowerBound), bounds.upperBound)
            }
            value.wrappedValue = clamped
        }
        self.rangeLower = bounds?.lowerBound
        self.rangeUpper = bounds?.upperBound
        self.step = step
        self.customLabel = nil
    }

    nonisolated public init(
        value: Binding<Int>,
        in bounds: ClosedRange<Int>? = nil,
        step: Int = 1,
        @ViewBuilder label: () -> LabelView
    ) {
        self.title = ""
        self.getter = { Double(value.wrappedValue) }
        self.setter = { newVal in
            var intVal = Int(newVal.rounded())
            if let bounds {
                intVal = min(max(intVal, bounds.lowerBound), bounds.upperBound)
            }
            value.wrappedValue = intVal
        }
        self.rangeLower = bounds.map { Double($0.lowerBound) }
        self.rangeUpper = bounds.map { Double($0.upperBound) }
        self.step = Double(step)
        self.customLabel = label()
    }

    nonisolated public init(
        value: Binding<Double>,
        in bounds: ClosedRange<Double>? = nil,
        step: Double = 1.0,
        @ViewBuilder label: () -> LabelView
    ) {
        self.title = ""
        self.getter = { value.wrappedValue }
        self.setter = { newVal in
            var clamped = newVal
            if let bounds {
                clamped = min(max(clamped, bounds.lowerBound), bounds.upperBound)
            }
            value.wrappedValue = clamped
        }
        self.rangeLower = bounds?.lowerBound
        self.rangeUpper = bounds?.upperBound
        self.step = step
        self.customLabel = label()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let hidesLabel = modifiers.labelsHidden ?? environment.inheritedStyles.labelsHidden == true
        if let steps {
            reconciler.releaseWidget(of: node)
            let id = node.identity.appending(.slot(1))
            let child = reconciler.reconcile(
                view: _StepButtons(label: hidesLabel ? nil : customLabel, steps: steps),
                existing: node.childrenByIdentity[id], identity: id,
                environment: environment, modifiers: modifiers, parent: node
            )
            reconciler.replaceChildren(of: node, with: [child])
            return
        }
        var props = WidgetProperties()
        props.title = hidesLabel && customLabel != nil ? _labelText(of: customLabel) : title
        props.doubleValue = getter()
        props.rangeLower = rangeLower
        props.rangeUpper = rangeUpper
        props.stepValue = step
        modifiers.applying(to: &props, environment: environment)
        let setFn = setter, editingChanged = editingChanged
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .stepper, properties: props),
            doubleChanged: {
                editingChanged?(true)
                setFn($0)
                editingChanged?(false)
            }
        )
        if !hidesLabel, let customLabel {
            let childID = node.identity.appending(.slot(0))
            let childNode = reconciler.reconcile(
                view: customLabel,
                existing: node.childrenByIdentity[childID],
                identity: childID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            reconciler.attachChildren([childNode], to: node)
        }
    }
}

// MARK: - Link & Menu

public struct Link<LabelView: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    public let destination: URL
    nonisolated(unsafe) private let customLabel: LabelView?

    @_disfavoredOverload
    nonisolated public init(_ title: String, destination: URL) where LabelView == Text {
        self.title = title
        self.destination = destination
        self.customLabel = nil
    }

    nonisolated public init(destination: URL, @ViewBuilder label: () -> LabelView) {
        self.title = ""
        self.destination = destination
        self.customLabel = label()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if environment.inheritedStyles.drawsButtons {
            // As in SwiftUI, it is a button like the others in the style.
            var modifiers = modifiers
            modifiers.accessibilityTraits = (modifiers.accessibilityTraits ?? [])
                .union(AccessibilityTraits.isLink.subtracting(modifiers.removedAccessibilityTraits))
            Button(title: customLabel == nil ? title : nil, systemImage: nil, role: nil, action: { [destination] in environment.openURL(destination) }, customLabel: customLabel)
                ._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return
        }
        var props = WidgetProperties()
        if customLabel == nil {
            props.title = title
        }
        props.urlString = destination.absoluteString
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .link, properties: props),
            action: { [destination] in environment.openURL(destination) }
        )
        if let customLabel {
            let childID = node.identity.appending(.slot(0))
            let childNode = reconciler.reconcile(
                view: customLabel,
                existing: node.childrenByIdentity[childID],
                identity: childID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            reconciler.attachChildren([childNode], to: node)
        }
    }
}

public struct Menu<LabelView: View, Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    public let systemImage: String?
    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) private let customLabel: LabelView?
    var primaryAction: (@MainActor () -> Void)?

    @_disfavoredOverload
    nonisolated public init(_ title: String, @ViewBuilder content: () -> Content) where LabelView == Text {
        self.title = title
        self.systemImage = nil
        self.content = content()
        self.customLabel = nil
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String, systemImage: String, @ViewBuilder content: () -> Content) where LabelView == TepCore.Label<Text, Image> {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
        self.customLabel = nil
    }

    nonisolated public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> LabelView) {
        self.title = ""
        self.systemImage = nil
        self.content = content()
        self.customLabel = label()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if let primaryAction, let customLabel {
            reconciler.releaseWidget(of: node)
            let id = node.identity.appending(.slot(2))
            let child = reconciler.reconcile(
                view: _MenuWithAction(label: customLabel, content: content, action: primaryAction),
                existing: node.childrenByIdentity[id], identity: id,
                environment: environment, modifiers: modifiers, parent: node
            )
            reconciler.replaceChildren(of: node, with: [child])
            return
        }
        if reconciler.showsStyled(on: node, environment: environment, modifiers: modifiers, configuration: MenuStyleConfiguration(
            label: customLabel.map { _StyleContent($0) }
                ?? systemImage.map { _StyleContent(TepCore.Label(title, systemImage: $0)) } ?? _StyleContent(Text(verbatim: title)),
            content: _StyleContent(content)
        )) { return }
        var props = WidgetProperties()
        var customLabel = customLabel
        if let systemImage, environment.labelStyle(title: title, symbol: systemImage) != nil {
            customLabel = TepCore.Label(title, systemImage: systemImage) as? LabelView
        } else {
            props.title = title
            props.systemImage = systemImage
        }
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .menu, properties: props)
        )
        var contentEnvironment = environment
        contentEnvironment.leaveBar()
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: contentEnvironment,
            modifiers: ModifierContext(),
            parent: node
        )
        var attached = [childNode]
        if let customLabel {
            let labelID = node.identity.appending(.slot(1))
            let labelNode = reconciler.reconcile(
                view: customLabel,
                existing: node.childrenByIdentity[labelID],
                identity: labelID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            attached.append(labelNode)
        }
        reconciler.attachChildren(attached, to: node)
    }
}

extension Menu where LabelView == _StyleContent, Content == _StyleContent {
    nonisolated public init(_ configuration: MenuStyleConfiguration) {
        self.init { configuration.content } label: { configuration.label }
    }
}

// MARK: - Form, DisclosureGroup, GroupBox, NavigationLink

extension Form where Content == _StyleContent {
    nonisolated public init(_ configuration: FormStyleConfiguration) { self.init { configuration.content } }
}

public struct Form<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content

    nonisolated public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if reconciler.showsStyled(
            on: node, environment: environment, modifiers: modifiers, configuration: FormStyleConfiguration(content: _StyleContent(content))
        ) { return }
        if environment.formStyle == .columns {
            var columns = environment
            columns.isFormRow = true
            let id = node.identity.appending(.slot(1))
            let grid = Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 10) { content }
            let child = reconciler.reconcile(
                view: grid, existing: node.childrenByIdentity[id], identity: id,
                environment: columns, modifiers: modifiers, parent: node
            )
            reconciler.replaceChildren(of: node, with: [child])
            return
        }
        var props = WidgetProperties()
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .form, properties: props)
        )
        var environment = environment
        environment.isInGroupedForm = true
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
    }
}

public struct DisclosureGroup<LabelView: View, Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    private let isExpandedBinding: Binding<Bool>?
    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) private let customLabel: LabelView?

    @_disfavoredOverload
    nonisolated public init(_ title: String, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content) where LabelView == Text {
        self.title = title
        self.isExpandedBinding = isExpanded
        self.content = content()
        self.customLabel = nil
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String, @ViewBuilder content: () -> Content) where LabelView == Text {
        self.title = title
        self.isExpandedBinding = nil
        self.content = content()
        self.customLabel = nil
    }

    nonisolated public init(
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> LabelView
    ) {
        self.title = ""
        self.isExpandedBinding = isExpanded
        self.content = content()
        self.customLabel = label()
    }

    nonisolated public init(
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> LabelView
    ) {
        self.title = ""
        self.isExpandedBinding = nil
        self.content = content()
        self.customLabel = label()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        // Without a binding the group keeps its own state, collapsed at first, as in SwiftUI.
        let own: _DisclosureState
        if let existing = node.stateBackings[_DisclosureState.slot] as? _DisclosureState {
            own = existing
        } else {
            own = _DisclosureState()
            node.stateBackings[_DisclosureState.slot] = own
        }
        let expanded = isExpandedBinding?.wrappedValue ?? own.isExpanded
        let binding = isExpandedBinding
        let boolHandler: (@MainActor (Bool) -> Void)? = if let binding {
            { @MainActor newValue in binding.wrappedValue = newValue }
        } else {
            { @MainActor [weak node, weak own] newValue in
                guard let node, let own, own.isExpanded != newValue else { return }
                own.isExpanded = newValue
                node.markDirty()
            }
        }
        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            self._reconcile(into: node, reconciler: reconciler, environment: node.environment, modifiers: modifiers)
            reconciler.propagateChildAttachmentUpward(from: node)
        }
        if reconciler.showsStyled(on: node, environment: environment, modifiers: modifiers, configuration: DisclosureGroupStyleConfiguration(
            label: customLabel.map { _StyleContent($0) } ?? _StyleContent(Text(verbatim: title)), content: _StyleContent(content),
            isExpanded: binding ?? Binding(get: { own.isExpanded }, set: { boolHandler?($0) })
        )) { return }
        var props = WidgetProperties()
        props.title = title
        props.isExpanded = expanded
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .disclosureGroup, properties: props),
            boolChanged: boolHandler
        )

        var attached: [ViewNode] = []
        if let customLabel {
            let labelID = node.identity.appending(.slot(1))
            let labelNode = reconciler.reconcile(
                view: customLabel,
                existing: node.childrenByIdentity[labelID],
                identity: labelID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            attached.append(labelNode)
        }
        if expanded {
            let childID = node.identity.appending(.slot(0))
            let childNode = reconciler.reconcile(
                view: content,
                existing: node.childrenByIdentity[childID],
                identity: childID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            attached.append(childNode)
        }
        reconciler.attachChildren(attached, to: node)
    }
}

extension GroupBox where LabelView == _StyleContent, Content == _StyleContent {
    nonisolated public init(_ configuration: GroupBoxStyleConfiguration) {
        title = nil
        content = configuration.content
        customLabel = configuration.label.view == nil ? nil : configuration.label
    }
}

/// Whether a `DisclosureGroup` without a binding is open.
@MainActor
final class _DisclosureState {
    static let slot = 97
    var isExpanded = false
}

public struct GroupBox<LabelView: View, Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String?
    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) private let customLabel: LabelView?

    @_disfavoredOverload
    nonisolated public init(_ title: String? = nil, @ViewBuilder content: () -> Content) where LabelView == Text {
        self.title = title
        self.content = content()
        self.customLabel = nil
    }

    nonisolated public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> LabelView) {
        self.title = nil
        self.content = content()
        self.customLabel = label()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if reconciler.showsStyled(on: node, environment: environment, modifiers: modifiers, configuration: GroupBoxStyleConfiguration(
            label: customLabel.map { _StyleContent($0) } ?? _StyleContent(title.map { Text(verbatim: $0) }), content: _StyleContent(content)
        )) { return }
        var props = WidgetProperties()
        props.title = title
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .groupBox, properties: props)
        )
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        var attached = [childNode]
        if let customLabel {
            let labelID = node.identity.appending(.slot(1))
            let labelNode = reconciler.reconcile(
                view: customLabel,
                existing: node.childrenByIdentity[labelID],
                identity: labelID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            attached.append(labelNode)
        }
        reconciler.attachChildren(attached, to: node)
    }
}

// MARK: - Lazy Stacks & Grid

public struct LazyVStack<Content: View>: View {
    public let alignment: HorizontalAlignment
    public let spacing: Double?
    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) var pinnedViews: PinnedScrollableViews = []

    nonisolated public init(
        alignment: HorizontalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing.map(Double.init)
        self.content = content()
    }

    public var body: some View {
        var stack = VStack(alignment: alignment, spacing: spacing.map { CGFloat($0) }) { content }
        stack.isLazy = true
        stack.pinnedViews = pinnedViews
        return stack
    }
}

public struct LazyHStack<Content: View>: View {
    public let alignment: VerticalAlignment
    public let spacing: Double?
    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) var pinnedViews: PinnedScrollableViews = []

    nonisolated public init(
        alignment: VerticalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing.map(Double.init)
        self.content = content()
    }

    public var body: some View {
        var stack = HStack(alignment: alignment, spacing: spacing.map { CGFloat($0) }) { content }
        stack.pinnedViews = pinnedViews
        return stack
    }
}

public struct Grid<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let alignment: Alignment
    public let horizontalSpacing: Double?
    public let verticalSpacing: Double?
    nonisolated(unsafe) public let content: Content

    nonisolated public init(
        alignment: Alignment = .center,
        horizontalSpacing: Double? = nil,
        verticalSpacing: Double? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.alignment = alignment
        props.spacing = verticalSpacing ?? horizontalSpacing ?? 8
        props.gridHorizontalSpacing = horizontalSpacing ?? verticalSpacing ?? 8
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .grid, properties: props)
        )
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
    }
}

public struct GridRow<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let alignment: VerticalAlignment?
    nonisolated(unsafe) public let content: Content

    nonisolated public init(alignment: VerticalAlignment? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.verticalAlignment = alignment
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .gridRow, properties: props)
        )
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
    }
}

// MARK: - Shapes

public protocol Shape: View, Animatable {
    nonisolated var shapeKind: String { get }
    nonisolated var shapeCornerRadius: Double? { get }
    nonisolated func path(in rect: CGRect) -> Path
}

public struct FilledShapeView<S: Shape>: _BuiltinView, Animatable {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public private(set) var shape: S
    nonisolated public var animatableData: S.AnimatableData {
        get { shape.animatableData }
        set { shape.animatableData = newValue }
    }
    public let fillColor: ColorValue
    public let strokeColor: ColorValue?
    public let strokeWidth: Double?
    public let gradientStops: [GradientStop]?
    public let gradientStart: UnitPoint?
    public let gradientEnd: UnitPoint?
    public let isRadialGradient: Bool
    /// A gradient that isn't a linear one.
    var paint: _ShapePaint?
    var strokePaint: _ShapePaint?
    /// A style that is a view.
    var viewStyle: (any _ViewPaintingStyle)?
    var eoFill = false
    var dash: [Double] = []
    var ends: StrokeEnds?

    public init(
        shape: S,
        fillColor: ColorValue,
        strokeColor: ColorValue? = nil,
        strokeWidth: Double? = nil,
        gradientStops: [GradientStop]? = nil,
        gradientStart: UnitPoint? = nil,
        gradientEnd: UnitPoint? = nil,
        isRadialGradient: Bool = false
    ) {
        self.shape = shape
        self.fillColor = fillColor
        self.strokeColor = strokeColor
        self.strokeWidth = strokeWidth
        self.gradientStops = gradientStops
        self.gradientStart = gradientStart
        self.gradientEnd = gradientEnd
        self.isRadialGradient = isRadialGradient
    }

    public func stroke<ST: ShapeStyle>(_ content: ST, lineWidth: CGFloat = 1, antialiased: Bool = true) -> FilledShapeView<S> {
        stroke(content, style: StrokeStyle(lineWidth: lineWidth))
    }

    public func stroke<ST: ShapeStyle>(_ content: ST, style: StrokeStyle, antialiased: Bool = true) -> FilledShapeView<S> {
        var view = FilledShapeView(
            shape: shape,
            fillColor: fillColor,
            strokeColor: content.resolvedColorValue ?? .primary,
            strokeWidth: Double(style.lineWidth),
            gradientStops: gradientStops,
            gradientStart: gradientStart,
            gradientEnd: gradientEnd,
            isRadialGradient: isRadialGradient
        )
        view.paint = paint
        view.eoFill = eoFill
        view.viewStyle = viewStyle
        view.strokePaint = (content as? any _PaintingStyle)?.paint
        view.dash = style.dash
        view.ends = StrokeEnds(style)
        return view
    }

    public func strokeBorder<ST: ShapeStyle>(_ content: ST, lineWidth: CGFloat = 1, antialiased: Bool = true) -> FilledShapeView<S> {
        _ = antialiased
        return stroke(content, lineWidth: lineWidth)
    }

    public func strokeBorder<ST: ShapeStyle>(_ content: ST, style: StrokeStyle, antialiased: Bool = true) -> FilledShapeView<S> {
        _ = antialiased
        return stroke(content, style: style)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var modifiers = modifiers
        if viewStyle == nil, paint == nil, gradientStops == nil, fillColor.opacity == 0 { modifiers.letTouchesThrough() }
        if let painting = viewStyle?.painting {
            let outline = strokeColor.map { color in
                var view = StrokedShapeView(shape: shape, strokeColor: color, lineWidth: strokeWidth ?? 1)
                view.strokePaint = strokePaint
                view.dash = dash
                view.ends = ends
                return view
            }
            let id = node.identity.appending(.slot(92))
            let child = reconciler.reconcile(
                view: painting.clipShape(shape).overlay { outline }, existing: node.childrenByIdentity[id], identity: id,
                environment: environment, modifiers: modifiers, parent: node
            )
            reconciler.releaseWidget(of: node)
            return reconciler.replaceChildren(of: node, with: [child])
        }
        var props = WidgetProperties()
        if let path = shape as? Path {
            // A path is its own outline, wherever that is: hosts draw it as a canvas. As a shape
            // it would be a rectangle filling the space offered.
            var commands: [CanvasDrawCommand] = []
            let box = path.boundingRect
            let linear = gradientStops.map { _ShapePaint(kind: .linear, stops: $0, start: gradientStart ?? .top, end: gradientEnd ?? .bottom) }
            if let fill = paint ?? linear {
                commands += fill.commands(path.elements, placed: fill.placed(in: box), eoFill: eoFill)
            } else if fillColor.opacity > 0, fillColor != .clear {
                commands += CanvasDrawCommand.painting(path.elements, with: .color(fillColor), eoFill: eoFill)
            }
            if let strokeColor, let strokeWidth {
                let paint = strokePaint ?? _ShapePaint(color: strokeColor)
                commands += paint.commands(
                    path.elements, placed: paint.placed(in: box), stroke: CanvasStroke(lineWidth: strokeWidth, dash: dash, ends: ends)
                )
            }
            props.shapeKind = path.shapeKind
            props.canvasCommands = commands
            modifiers.applying(to: &props, environment: environment)
            _ = reconciler.upsertWidget(on: node, descriptor: WidgetDescriptor(kind: .canvas, properties: props))
            return
        }
        let followsContainer = shape is ContainerRelativeShape && environment.containerShape != nil
        if shape.isDrawn(in: modifiers.frame) || followsContainer || isRadialGradient || paint != nil || strokePaint != nil || eoFill || !dash.isEmpty {
            let start = gradientStart ?? (isRadialGradient ? .center : .top)
            let stops = gradientStops.map {
                isRadialGradient ? _ShapePaint(kind: .radial, stops: $0, start: start, to: 100)
                    : _ShapePaint(kind: .linear, stops: $0, start: start, end: gradientEnd ?? .bottom)
            }
            _ShapeDrawing(
                path: shape.outline(following: environment), fill: fillColor, paint: paint ?? stops, eoFill: eoFill,
                stroke: strokeColor, strokePaint: strokePaint, lineWidth: strokeWidth ?? 1, dash: dash, ends: ends
            )
            .reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return
        }
        let container = (shape as? ContainerRelativeShape)?.resolved(in: environment)
        props.shapeKind = container?.kind ?? shape.shapeKind
        props.cornerRadius = container == nil ? shape.shapeCornerRadius : container?.cornerRadius
        if let stops = gradientStops, stops.count >= 2 {
            props.gradientStops = stops
            props.gradientStart = gradientStart
            props.gradientEnd = gradientEnd
            props.color = nil
        } else {
            props.color = fillColor
        }
        props.strokeColor = strokeColor
        props.strokeWidth = strokeWidth
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .shape, properties: props)
        )
    }
}

public extension Shape {
    nonisolated var shapeKind: String { "custom" }
    nonisolated var shapeCornerRadius: Double? { nil }

    var body: _CustomShapeView<Self> {
        _CustomShapeView(shape: self)
    }

    /// With `eoFill`, parts of the path that lie in others are holes.
    func fill(style: FillStyle) -> FilledShapeView<Self> { fill(Color.primary, style: style) }

    func fill<S: ShapeStyle>(_ content: S, style: FillStyle) -> FilledShapeView<Self> {
        var view = fill(content)
        view.eoFill = style.isEOFilled
        return view
    }

    func fill<S: ShapeStyle>(_ content: S) -> FilledShapeView<Self> {
        if let linear = content as? LinearGradient {
            let stops = linear.gradient.stops
            return FilledShapeView(
                shape: self,
                fillColor: stops.first?.color ?? .primary,
                gradientStops: stops,
                gradientStart: linear.startPoint,
                gradientEnd: linear.endPoint,
                isRadialGradient: false
            )
        }
        if let radial = content as? RadialGradient {
            let stops = radial.gradient.stops
            var view = FilledShapeView(
                shape: self,
                fillColor: stops.first?.color ?? .primary,
                gradientStops: stops,
                gradientStart: radial.center,
                gradientEnd: nil,
                isRadialGradient: true
            )
            view.paint = radial.paint
            return view
        }
        if let paint = (content as? any _PaintingStyle)?.paint {
            var view = FilledShapeView(shape: self, fillColor: content.resolvedColorValue ?? .primary)
            view.paint = paint
            return view
        }
        var view = FilledShapeView(shape: self, fillColor: content.resolvedColorValue ?? .primary)
        view.viewStyle = content as? any _ViewPaintingStyle
        return view
    }

    nonisolated func path(in rect: CGRect) -> Path {
        switch shapeKind {
        case "circle":
            let side = min(rect.width, rect.height)
            return Path(ellipseIn: CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side))
        case "ellipse":
            return Path(ellipseIn: rect)
        case "roundedRectangle":
            return Path(roundedRect: rect, cornerRadius: CGFloat(shapeCornerRadius ?? 0))
        case "capsule":
            return Path(roundedRect: rect, cornerRadius: min(rect.size.width, rect.size.height) / 2.0)
        default:
            return Path(rect)
        }
    }
}

public struct Rectangle: Shape, _BuiltinView, Equatable, Sendable {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public var shapeKind: String { "rectangle" }
    nonisolated public var shapeCornerRadius: Double? { nil }

    nonisolated public init() {}

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if reconcilePainted(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers) { return }
        var props = WidgetProperties()
        props.shapeKind = shapeKind
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .shape, properties: props)
        )
    }
}

public struct RoundedRectangle: Shape, _BuiltinView, Equatable, Sendable {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public let cornerRadius: Double
    nonisolated public let style: RoundedCornerStyle
    nonisolated public var shapeKind: String { "roundedRectangle" }
    nonisolated public var shapeCornerRadius: Double? { cornerRadius }

    nonisolated public init(cornerRadius: CGFloat, style: RoundedCornerStyle = .circular) {
        self.cornerRadius = Double(cornerRadius)
        self.style = style
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if reconcilePainted(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers) { return }
        var props = WidgetProperties()
        props.shapeKind = shapeKind
        props.cornerRadius = cornerRadius
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .shape, properties: props)
        )
    }
}

public struct Circle: Shape, _BuiltinView, Equatable, Sendable {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public var shapeKind: String { "circle" }
    nonisolated public var shapeCornerRadius: Double? { 9999 }

    nonisolated public init() {}

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if reconcilePainted(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers) { return }
        if isDrawn(in: modifiers.frame) {
            _CustomShapeView(shape: self)._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return
        }
        var props = WidgetProperties()
        props.shapeKind = shapeKind
        props.cornerRadius = shapeCornerRadius
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .shape, properties: props)
        )
    }
}

public struct Capsule: Shape, _BuiltinView, Equatable, Sendable {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public var shapeKind: String { "capsule" }
    nonisolated public var shapeCornerRadius: Double? { 9999 }

    nonisolated public init() {}

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if reconcilePainted(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers) { return }
        var props = WidgetProperties()
        props.shapeKind = shapeKind
        props.cornerRadius = shapeCornerRadius
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .shape, properties: props)
        )
    }
}

public struct Ellipse: Shape, _BuiltinView, Equatable, Sendable {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public var shapeKind: String { "ellipse" }
    nonisolated public var shapeCornerRadius: Double? { 9999 }

    nonisolated public init() {}

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if reconcilePainted(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers) { return }
        var props = WidgetProperties()
        props.shapeKind = shapeKind
        props.cornerRadius = shapeCornerRadius
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .shape, properties: props)
        )
    }
}

struct _ContainerShape: Equatable, Sendable {
    var kind: String
    var cornerRadius: Double?
    /// Of the corners, if they aren't all the same.
    var radii: RectangleCornerRadii?
}

private struct ContainerShapeKey: EnvironmentKey {
    static var defaultValue: _ContainerShape? { nil }
}

private struct BackgroundStyleColorKey: EnvironmentKey {
    static var defaultValue: ColorValue? { nil }
}

private struct HidesColumnHeadersKey: EnvironmentKey {
    static var defaultValue: Bool { false }
}

extension EnvironmentValues {
    var containerShape: _ContainerShape? {
        get { self[ContainerShapeKey.self] }
        set { self[ContainerShapeKey.self] = newValue }
    }

    var backgroundStyleColor: ColorValue? {
        get { self[BackgroundStyleColorKey.self] }
        set { self[BackgroundStyleColorKey.self] = newValue }
    }

    var hidesColumnHeaders: Bool {
        get { self[HidesColumnHeadersKey.self] }
        set { self[HidesColumnHeadersKey.self] = newValue }
    }
}

public struct ContainerRelativeShape: Shape, _BuiltinView, Equatable, Sendable {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public var shapeKind: String { "roundedRectangle" }
    nonisolated public var shapeCornerRadius: Double? { 12 }

    var insetAmount = 0.0

    nonisolated public init() {}

    /// The container's shape. An inset one has a smaller corner radius, which keeps the edges parallel.
    func resolved(in environment: EnvironmentValues) -> _ContainerShape {
        var shape = environment.containerShape ?? _ContainerShape(kind: shapeKind, cornerRadius: shapeCornerRadius)
        if shape.kind == "roundedRectangle", let radius = shape.cornerRadius { shape.cornerRadius = max(0, radius - insetAmount) }
        return shape
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if reconcilePainted(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers) { return }
        if isDrawn(in: modifiers.frame) || environment.containerShape != nil {
            _ShapeDrawing(path: outline(following: environment), fill: modifiers.foregroundColor ?? environment.foregroundColor ?? .primary)
                .reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return
        }
        var props = WidgetProperties()
        let shape = resolved(in: environment)
        props.shapeKind = shape.kind
        props.cornerRadius = shape.cornerRadius
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .shape, properties: props)
        )
    }
}

public struct DefaultGlassEffectShape: Shape, _BuiltinView, Equatable, Sendable {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public var shapeKind: String { "capsule" }
    nonisolated public var shapeCornerRadius: Double? { 9999 }

    nonisolated public init() {}

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if reconcilePainted(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers) { return }
        var props = WidgetProperties()
        props.shapeKind = shapeKind
        props.cornerRadius = shapeCornerRadius
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .shape, properties: props)
        )
    }
}

public extension Shape where Self == Rectangle {
    nonisolated static var rect: Rectangle { Rectangle() }
}

public extension Shape where Self == RoundedRectangle {
    nonisolated static func rect(
        cornerRadius: CGFloat,
        style: RoundedCornerStyle = .circular
    ) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: style)
    }
}

public extension Shape where Self == Circle {
    nonisolated static var circle: Circle { Circle() }
}

public extension Shape where Self == Capsule {
    nonisolated static var capsule: Capsule { Capsule() }
}

public extension Shape where Self == Ellipse {
    nonisolated static var ellipse: Ellipse { Ellipse() }
}

public extension Shape where Self == ContainerRelativeShape {
    nonisolated static var containerRelative: ContainerRelativeShape { ContainerRelativeShape() }
}

// MARK: - ContentUnavailableView, GeometryReader, ViewThatFits

public struct ContentUnavailableView<Label: View, Description: View, Actions: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    public let systemImage: String
    public let descriptionText: String?
    nonisolated(unsafe) private let customLabel: AnyView?
    private let customDescription: AnyView?
    private let customActions: AnyView?

    nonisolated init(title: String, systemImage: String, description: String?) {
        self.title = title
        self.systemImage = systemImage
        self.descriptionText = description
        self.customLabel = nil
        self.customDescription = nil
        self.customActions = nil
    }

    nonisolated public init(
        @ViewBuilder label: () -> Label,
        @ViewBuilder description: () -> Description = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.title = ""
        self.systemImage = ""
        self.descriptionText = nil
        self.customLabel = AnyView(label())
        self.customDescription = Description.self == EmptyView.self ? nil : AnyView(description())
        self.customActions = Actions.self == EmptyView.self ? nil : AnyView(actions())
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = title
        props.systemImage = systemImage
        props.subtitle = descriptionText
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .contentUnavailable, properties: props)
        )
        var attached: [ViewNode] = []
        if let customLabel {
            let id = node.identity.appending(.slot(0))
            var labelEnvironment = environment
            labelEnvironment.stacksLabels = true
            attached.append(reconciler.reconcile(
                view: customLabel,
                existing: node.childrenByIdentity[id],
                identity: id,
                environment: labelEnvironment,
                modifiers: ModifierContext(),
                parent: node
            ))
        }
        if let customDescription {
            let id = node.identity.appending(.slot(1))
            var descriptionEnvironment = environment
            descriptionEnvironment.foregroundColor = .secondary
            descriptionEnvironment.inheritedStyles.textAlignment = .center
            attached.append(reconciler.reconcile(
                view: customDescription,
                existing: node.childrenByIdentity[id],
                identity: id,
                environment: descriptionEnvironment,
                modifiers: ModifierContext(),
                parent: node
            ))
        }
        if let customActions {
            let id = node.identity.appending(.slot(2))
            attached.append(reconciler.reconcile(
                view: customActions,
                existing: node.childrenByIdentity[id],
                identity: id,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            ))
        }
        if !attached.isEmpty {
            reconciler.attachChildren(attached, to: node)
        }
    }
}

public extension ContentUnavailableView where Label == TepCore.Label<Text, Image>, Description == Text?, Actions == EmptyView {
    @_disfavoredOverload
    nonisolated init(_ title: String, systemImage: String, description: Text? = nil) {
        self.init(title: title, systemImage: systemImage, description: description?.content)
    }
}

/// The parts of the view that `ContentUnavailableView.search` is.
public struct SearchUnavailableContent {
    public struct Label: View { public var body: some View { EmptyView() } }
    public struct Description: View { public var body: some View { EmptyView() } }
    public struct Actions: View { public var body: some View { EmptyView() } }
}

public extension ContentUnavailableView
where Label == SearchUnavailableContent.Label, Description == SearchUnavailableContent.Description, Actions == SearchUnavailableContent.Actions {
    /// The standard empty-search view (SwiftUI's `ContentUnavailableView.search`).
    nonisolated static var search: Self {
        Self(title: "No Results", systemImage: "magnifyingglass", description: "Check the spelling or try a new search.")
    }

    /// The standard empty-search view naming the query.
    nonisolated static func search(text: String) -> Self {
        Self(title: "No Results for \u{201C}\(text)\u{201D}", systemImage: "magnifyingglass",
             description: "Check the spelling or try a new search.")
    }
}

public struct GeometryProxy: Equatable, Sendable {
    public let size: CGSize
    private(set) var source: PositionSource?

    init(size: CGSize, source: PositionSource) {
        self.size = size
        self.source = source
    }

    nonisolated public init(size: CGSize = CGSize(width: 800, height: 600)) {
        self.size = size
    }

    nonisolated public init(size: LayoutSize) {
        self.size = CGSize(width: size.width, height: size.height)
    }

    /// Where the view is in `coordinateSpace`. Hosts report positions after layout, so the first
    /// value is at zero and the real one follows.
    public func frame(in coordinateSpace: CoordinateSpace) -> CGRect {
        guard coordinateSpace != .local else { return CGRect(origin: .zero, size: size) }
        return CGRect(origin: source?.origin(in: coordinateSpace) ?? .zero, size: size)
    }

    /// The part of the scroll view around this view that is seen, from the view's own origin. Nil without one, and until
    /// the host has laid it out. Spaces with a name of the app's have no size yet.
    public func bounds(of coordinateSpace: NamedCoordinateSpace) -> CGRect? {
        guard let source, let space = source.spaces[coordinateSpace.name] else { return nil }
        guard let sizeWanted = space.onSizeUse else {
            _hasNoEffectYet()
            return nil
        }
        MainActor.assumeIsolated { sizeWanted() }
        let origin = source.origin(in: coordinateSpace.coordinateSpace)
        guard let size = space.size, source.isComplete else { return nil }
        return CGRect(origin: CGPoint(x: -origin.x, y: -origin.y), size: size)
    }
}

public struct GeometryReader<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) private let content: @MainActor (GeometryProxy) -> Content

    nonisolated public init(@ViewBuilder content: @escaping @MainActor (GeometryProxy) -> Content) {
        self.content = content
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        // The reader fills the space offered to it and its host reports the size it was laid out
        // at; until then (and on hosts that never report) the viewport stands in.
        let laidOut = node.lastGeometryValue as? CGSize
        let width: Double = modifiers.widthInFrame ?? laidOut.map { Double($0.width) } ?? Double(environment.viewportWidth)
        let height: Double = modifiers.heightInFrame ?? laidOut.map { Double($0.height) } ?? Double(environment.viewportHeight)
        let source = node.positionSource ?? PositionSource()
        node.positionSource = source
        source.spaces = environment.coordinateSpaces
        source.windowSize = environment.sizeOfWindow
        source.containerShape = environment.containerShape
        (source.fold, source.layoutDirection) = (environment.foldingFeature, environment.layoutDirection)
        source.onChange = { [weak node] in node?.markDirty() }
        source.onFirstUse = { [weak node] in node?.markDirty() }
        source.isBuilding = true
        defer { source.isBuilding = false }
        let proxy = GeometryProxy(size: CGSize(width: width, height: height), source: source)
        var props = WidgetProperties()
        props.gestureKind = "geometry"
        props.ignoresChildMinSize = true
        modifiers.applying(to: &props, environment: environment)
        var frame = props.frame ?? FrameConstraints(alignment: .topLeading)
        if frame.width == nil && frame.maxWidth == nil { frame.maxWidth = .infinity }
        if frame.height == nil && frame.maxHeight == nil { frame.maxHeight = .infinity }
        // A reader fills its frame, whatever the alignment, and its content starts at the top.
        frame.alignment = .topLeading
        props.frame = frame
        func showWidget() {
            var props = props
            if source.isUsed { props.positionSources = (props.positionSources ?? []) + [source] }
            _ = reconciler.upsertWidget(
                on: node,
                descriptor: WidgetDescriptor(kind: .group, properties: props),
                geometryChanged: { [weak node] size in
                    guard let node else { return }
                    if let previous = node.lastGeometryValue as? CGSize,
                       abs(previous.width - size.width) < 0.5, abs(previous.height - size.height) < 0.5 {
                        return
                    }
                    node.lastGeometryValue = size
                    node.markDirty()
                }
            )
        }
        let reportsPosition = source.isUsed
        showWidget()
        var childEnv = environment
        let size = node.containerSize ?? ContainerSize()
        node.containerSize = size
        // A side that it doesn't know is that of what it is in.
        let knowsWidth = width > 1 && (laidOut != nil || modifiers.widthInFrame != nil)
        let knowsHeight = height > 1 && (laidOut != nil || modifiers.heightInFrame != nil)
        let (oldWidth, oldHeight) = (size.width, size.height)
        size.width = knowsWidth ? CGFloat(width) : environment.ownViewportWidth ?? environment.container?.readWidth
        size.height = knowsHeight ? CGFloat(height) : environment.ownViewportHeight ?? environment.container?.readHeight
        childEnv.container = size
        childEnv.ownViewportWidth = nil
        childEnv.ownViewportHeight = nil
        let evaluation = reconciler.evaluationCount
        defer {
            if size.width != oldWidth || size.height != oldHeight { reconciler.containerSizeChanged(in: node, since: evaluation) }
        }
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: reconciler.tracked(node) { content(proxy) },
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: childEnv,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
        // The content has just asked for its position for the first time.
        if source.isUsed, !reportsPosition { showWidget() }

        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            self._reconcile(into: node, reconciler: reconciler, environment: node.environment, modifiers: modifiers)
            reconciler.propagateChildAttachmentUpward(from: node)
        }
    }
}

/// Device hinge posture for foldable displays (flat, vertical book fold, horizontal tabletop fold).
public enum TepFoldPosture: String, Equatable, Hashable, Sendable {
    case flat
    case book
    case tabletop
}

/// Active display folding feature geometry in logical points/dp relative to the window content area.
public struct TepFoldingFeature: Equatable, Hashable, Sendable {
    public var posture: TepFoldPosture
    public var hingeStart: Double
    public var hingeEnd: Double

    public static let flat = TepFoldingFeature(posture: .flat, hingeStart: 0, hingeEnd: 0)

    nonisolated public init(posture: TepFoldPosture, hingeStart: Double, hingeEnd: Double) {
        self.posture = posture
        self.hingeStart = hingeStart.isFinite ? max(0, hingeStart) : 0
        self.hingeEnd = hingeEnd.isFinite ? max(self.hingeStart, hingeEnd) : self.hingeStart
    }
}

private struct FoldingFeatureKey: EnvironmentKey {
    static let defaultValue: TepFoldingFeature = .flat
}

public extension EnvironmentValues {
    /// Current foldable hinge posture and crease bounds (defaults to `.flat` on non-foldable hosts).
    var foldingFeature: TepFoldingFeature {
        get { self[FoldingFeatureKey.self] }
        set { self[FoldingFeatureKey.self] = newValue }
    }
}

/// A button or menu that is only its label.
private func _drawsNoEdges(_ props: WidgetProperties) -> Bool {
    ["plain", "borderless", "link"].contains(props.buttonStyleName ?? "")
}

@MainActor
private func _estimateIdealTreeSize(
    handle: WidgetHandle,
    backend: MockBackend
) -> LayoutSize {
    guard let widget = backend.widgets[handle] else { return .zero }
    let props = widget.descriptor.properties
    let paddingH = Double((props.padding?.leading ?? 0) + (props.padding?.trailing ?? 0))
    let paddingV = Double((props.padding?.top ?? 0) + (props.padding?.bottom ?? 0))

    if let w = props.frame?.width, w.isFinite, let h = props.frame?.height, h.isFinite {
        return LayoutSize(width: w + paddingH, height: h + paddingV)
    }

    let childSizes = widget.children.map { _estimateIdealTreeSize(handle: $0, backend: backend) }
    var natural: LayoutSize
    switch widget.descriptor.kind {
    case .hStack, .gridRow:
        let gap = props.spacing ?? 8
        let totalW = childSizes.reduce(0.0) { $0 + $1.width } + gap * Double(max(0, childSizes.count - 1))
        let maxH = childSizes.map(\.height).max() ?? 0
        natural = LayoutSize(width: totalW, height: maxH)
    case .vStack, .form, .list, .section:
        let gap = props.spacing ?? 8
        let maxW = childSizes.map(\.width).max() ?? 0
        let totalH = childSizes.reduce(0.0) { $0 + $1.height } + gap * Double(max(0, childSizes.count - 1))
        natural = LayoutSize(width: maxW, height: totalH)
    case .zStack, .group:
        let maxW = childSizes.map(\.width).max() ?? 0
        let maxH = childSizes.map(\.height).max() ?? 0
        natural = LayoutSize(width: maxW, height: maxH)
    case .menu:
        // Its first child is what it opens, which takes no room; its label, if a view, the second.
        let label = childSizes.count > 1
            ? childSizes[1]
            : DefaultMetricEstimator.estimateLabel(title: props.title, hasImage: props.systemImage != nil, font: props.font)
        let edges = _drawsNoEdges(props) ? 0.0 : 40.0 // 12 on each side and the arrow
        natural = LayoutSize(width: label.width + edges, height: max(edges == 0 ? 0 : 32, label.height))
    case .button where (props.title ?? "").isEmpty && !childSizes.isEmpty:
        let label = childSizes.map(\.width).max() ?? 0
        let height = childSizes.map(\.height).max() ?? 0
        natural = _drawsNoEdges(props)
            ? LayoutSize(width: label, height: height)
            : LayoutSize(width: max(44, label + 24), height: max(32, height))
    case .link where !childSizes.isEmpty, .navigationLink where !childSizes.isEmpty:
        natural = LayoutSize(width: childSizes.map(\.width).max() ?? 0, height: childSizes.map(\.height).max() ?? 0)
    default:
        natural = DefaultMetricEstimator.estimate(descriptor: widget.descriptor, proposal: .unspecified)
    }

    if let w = props.frame?.width, w.isFinite { natural.width = w }
    else if let minW = props.frame?.minWidth, minW.isFinite { natural.width = max(natural.width, minW) }
    if let h = props.frame?.height, h.isFinite { natural.height = h }
    else if let minH = props.frame?.minHeight, minH.isFinite { natural.height = max(natural.height, minH) }

    return LayoutSize(width: natural.width + paddingH, height: natural.height + paddingV)
}

/// Size-aware `ViewThatFits`: measures each candidate subview's ideal size against the available
/// container dimensions along `axes` and mounts the first candidate that fits (or falls back to the last).
public struct ViewThatFits<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let axes: Axis.Set
    nonisolated(unsafe) public let content: Content

    nonisolated public init(in axes: Axis.Set = [.horizontal, .vertical], @ViewBuilder content: () -> Content) {
        self.axes = axes
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        node.environment = environment
        let candidates = _SubviewOwner.during(node) { reconciler.tracked(node) { _extractSubviewsCollection(from: content) } }
        guard !candidates.isEmpty else {
            reconciler.replaceChildren(of: node, with: [])
            return
        }

        // The size the host offers this view (SwiftUI decides from the proposal): a "proposal"
        // wrapper reports it. Until the first report, and for a height the host doesn't know, the
        // viewport stands in.
        let state: _ViewThatFitsState
        if let existing = node.stateBackings[_ViewThatFitsState.slot] as? _ViewThatFitsState {
            state = existing
        } else {
            state = _ViewThatFitsState()
            node.stateBackings[_ViewThatFitsState.slot] = state
        }
        let availW: Double = {
            if let w = modifiers.widthInFrame, w.isFinite { return w }
            if let mw = modifiers.maxWidthInFrame, mw.isFinite { return mw }
            if let proposed = state.proposedWidth { return proposed }
            return Double(environment.viewportWidth)
        }()
        let availH: Double = {
            if let h = modifiers.heightInFrame, h.isFinite { return h }
            if let mh = modifiers.maxHeightInFrame, mh.isFinite { return mh }
            return state.proposedHeight ?? Double(environment.viewportHeight)
        }()

        var chosenIndex = candidates.count - 1
        var isTooTall = false
        for (idx, candidate) in candidates.enumerated() {
            let probeBackend = MockBackend(autoFlush: true)
            probeBackend.largeImageData = .never
            let probeReconciler = Reconciler(backend: probeBackend)
            probeReconciler.isMeasurementProbe = true
            defer { probeReconciler.unmount() }
            // What the size comes from can change which candidate fits.
            reconciler.tracked(node) { probeReconciler.mount(EnvironmentModifierView(content: candidate) { $0 = environment }) }
            let ideal: LayoutSize
            if let rootHandle = probeBackend.rootHandle {
                ideal = _estimateIdealTreeSize(handle: rootHandle, backend: probeBackend)
            } else {
                ideal = .zero
            }
            let fitsH = !axes.contains(.horizontal) || ideal.width <= availW + 0.5
            let fitsV = !axes.contains(.vertical) || ideal.height <= availH + 0.5
            if fitsH && fitsV {
                chosenIndex = idx
                break
            }
            if fitsH { isTooTall = true }
        }
        // A stack can offer more only because a lower view is shown. If the taller one gives way again at once, it is so, and
        // the height that brought it back doesn't count from then on.
        if let shown = state.shown, chosenIndex < shown {
            state.wentBack = (.now, state.proposedHeight ?? 0)
        } else if let shown = state.shown, chosenIndex > shown, isTooTall, let last = state.wentBack, .now - last.at < .milliseconds(250) {
            state.misleadingHeight = last.height
        }
        state.shown = chosenIndex

        let childID = node.identity.appending(.slot(chosenIndex))
        let childNode = reconciler.reconcile(
            view: candidates[chosenIndex],
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        // A transparent wrapper whose host reports the size it is offered, not its own.
        var props = WidgetProperties()
        props.gestureKind = "proposal"
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            geometryChanged: { [weak node, weak state] size in
                guard let node, let state else { return }
                let width = Double(size.width)
                var height = axes.contains(.vertical) && size.height > 0 ? Double(size.height) : nil
                if let misleading = state.misleadingHeight {
                    if abs(misleading - (height ?? 0)) < 0.5 { height = state.proposedHeight } else { state.misleadingHeight = nil }
                }
                if let previous = state.proposedWidth, abs(previous - width) < 0.5, abs((state.proposedHeight ?? 0) - (height ?? 0)) < 0.5 { return }
                (state.proposedWidth, state.proposedHeight) = (width, height)
                node.markDirty()
            }
        )
        reconciler.attachChildren([childNode], to: node)
        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            self._reconcile(into: node, reconciler: reconciler, environment: node.environment, modifiers: modifiers)
            reconciler.propagateChildAttachmentUpward(from: node)
        }
    }
}

/// The size a `ViewThatFits` was last offered, as its host reported it, and what it chose.
@MainActor
final class _ViewThatFitsState {
    static let slot = 95
    var proposedWidth: Double?
    /// Nil if it is unlimited, or the host can't tell it from the view's own.
    var proposedHeight: Double?
    var shown: Int?
    /// When it last went back to an earlier view, and with which height (0 is unlimited).
    var wentBack: (at: ContinuousClock.Instant, height: Double)?
    var misleadingHeight: Double?
}
