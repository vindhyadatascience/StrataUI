// Core SwiftUI-compatible modifiers, environment injection, lifecycle hooks,
// identity overrides, keyboard shortcuts, and sheet/alert presentations.

// MARK: - Modifier Wrapper Views

public struct ModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let transform: @MainActor (inout ModifierContext) -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var nextModifiers = modifiers
        transform(&nextModifiers)
        let childIdentity = node.identity.appending(.slot(0))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: environment,
            modifiers: nextModifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public struct EnvironmentModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let transform: @MainActor (inout EnvironmentValues) -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var nextEnv = environment
        transform(&nextEnv)
        let childIdentity = node.identity.appending(.slot(0))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: nextEnv,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public struct ExplicitIDView<Content: View, ID: Hashable>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let explicitID: ID

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let childIdentity = node.identity.appending(.explicit(AnyHashableSendable(explicitID)))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public struct OnAppearView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let action: @MainActor () -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let childIdentity = node.identity.appending(.slot(0))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
        if !node.hasAppeared {
            node.hasAppeared = true
            action()
        }
    }
}

public struct OnChangeView<Content: View, Value: Equatable>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let value: Value
    let action: @MainActor (_ oldValue: Value, _ newValue: Value) -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let childIdentity = node.identity.appending(.slot(0))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])

        if let previous = node.previousObservedValue as? Value {
            if previous != value {
                node.previousObservedValue = value
                action(previous, value)
            }
        } else {
            node.previousObservedValue = value
        }
    }
}

public struct SheetPresentationView<Content: View, SheetContent: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let isPresented: Binding<Bool>
    let sheetContent: @MainActor () -> SheetContent

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.isPresented = isPresented.wrappedValue
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .sheet, properties: props)
        )

        var children: [ViewNode] = []
        let baseID = node.identity.appending(.slot(0))
        let baseNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[baseID],
            identity: baseID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        children.append(baseNode)

        if isPresented.wrappedValue {
            var sheetEnv = environment
            let binding = isPresented
            sheetEnv.dismiss = DismissAction {
                binding.wrappedValue = false
            }
            let sheetID = node.identity.appending(.slot(1))
            let sheetNode = reconciler.reconcile(
                view: sheetContent(),
                existing: node.childrenByIdentity[sheetID],
                identity: sheetID,
                environment: sheetEnv,
                modifiers: ModifierContext(),
                parent: node
            )
            children.append(sheetNode)
        }

        reconciler.attachChildren(children, to: node)
    }
}

public struct AlertPresentationView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let title: String
    let message: String?
    let isPresented: Binding<Bool>

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.isPresented = isPresented.wrappedValue
        props.alertTitle = title
        props.alertMessage = message
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .alert, properties: props)
        )

        let baseID = node.identity.appending(.slot(0))
        let baseNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[baseID],
            identity: baseID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([baseNode], to: node)
    }
}

// MARK: - View Extension Modifiers

public extension View {
    func padding(_ insets: EdgeInsets) -> ModifierView<Self> {
        ModifierView(content: self) { $0.padding = insets }
    }

    func padding(_ edges: Edge.Set = .all, _ length: Double = 16) -> ModifierView<Self> {
        padding(EdgeInsets(edges: edges, length: length))
    }

    func padding(_ length: Double) -> ModifierView<Self> {
        padding(.all, length)
    }

    func frame(
        width: Double? = nil,
        height: Double? = nil,
        alignment: Alignment = .center
    ) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.frame = FrameConstraints(width: width, height: height, alignment: alignment)
        }
    }

    func frame(
        minWidth: Double? = nil,
        idealWidth: Double? = nil,
        maxWidth: Double? = nil,
        minHeight: Double? = nil,
        idealHeight: Double? = nil,
        maxHeight: Double? = nil,
        alignment: Alignment = .center
    ) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.frame = FrameConstraints(
                minWidth: minWidth,
                idealWidth: idealWidth,
                maxWidth: maxWidth,
                minHeight: minHeight,
                idealHeight: idealHeight,
                maxHeight: maxHeight,
                alignment: alignment
            )
        }
    }

    func font(_ font: Font?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.font = font }
    }

    func foregroundStyle(_ color: Color) -> ModifierView<Self> {
        ModifierView(content: self) { $0.foregroundColor = color.value }
    }

    func foregroundColor(_ color: Color?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.foregroundColor = color?.value }
    }

    func background(_ color: Color) -> ModifierView<Self> {
        ModifierView(content: self) { $0.backgroundColor = color.value }
    }

    func opacity(_ opacity: Double) -> ModifierView<Self> {
        ModifierView(content: self) { $0.opacity = opacity }
    }

    func disabled(_ disabled: Bool) -> EnvironmentModifierView<Self> {
        EnvironmentModifierView(content: self) { env in
            if disabled {
                env.isEnabled = false
            }
        }
    }

    func environment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>, _ value: V) -> EnvironmentModifierView<Self> {
        EnvironmentModifierView(content: self) { env in
            env[keyPath: keyPath] = value
        }
    }

    func navigationTitle(_ title: String) -> ModifierView<Self> {
        ModifierView(content: self) { $0.navigationTitle = title }
    }

    func keyboardShortcut(_ key: KeyEquivalent, modifiers: EventModifiers = .command) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.keyboardShortcut = KeyboardShortcutDescriptor(key: String(key.character), modifiers: modifiers)
        }
    }

    func accessibilityLabel(_ label: String) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityLabel = label }
    }

    func help(_ text: String) -> ModifierView<Self> {
        ModifierView(content: self) { $0.helpText = text }
    }

    func id<ID: Hashable>(_ id: ID) -> ExplicitIDView<Self, ID> {
        ExplicitIDView(content: self, explicitID: id)
    }

    func onAppear(perform action: @escaping @MainActor () -> Void) -> OnAppearView<Self> {
        OnAppearView(content: self, action: action)
    }

    func onChange<V: Equatable>(
        of value: V,
        _ action: @escaping @MainActor (_ oldValue: V, _ newValue: V) -> Void
    ) -> OnChangeView<Self, V> {
        OnChangeView(content: self, value: value, action: action)
    }

    func sheet<SheetContent: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping @MainActor () -> SheetContent
    ) -> SheetPresentationView<Self, SheetContent> {
        SheetPresentationView(content: self, isPresented: isPresented, sheetContent: content)
    }

    func alert(
        _ title: String,
        isPresented: Binding<Bool>,
        message: String? = nil
    ) -> AlertPresentationView<Self> {
        AlertPresentationView(content: self, title: title, message: message, isPresented: isPresented)
    }

    func alert<Actions: View>(
        _ title: String,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions
    ) -> AlertPresentationView<Self> {
        _ = actions
        return AlertPresentationView(content: self, title: title, message: nil, isPresented: isPresented)
    }

    func alert<Actions: View, Message: View>(
        _ title: String,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message
    ) -> AlertPresentationView<Self> {
        _ = (actions, message)
        return AlertPresentationView(content: self, title: title, message: nil, isPresented: isPresented)
    }
}
