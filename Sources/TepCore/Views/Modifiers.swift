// Core SwiftUI-compatible modifiers, environment injection, lifecycle hooks,
// identity overrides, keyboard shortcuts, and sheet/alert presentations.

// MARK: - Modifier Wrapper Views

public struct ModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let splitsOnExistingFrame: Bool
    let transform: @MainActor (inout ModifierContext) -> Void

    nonisolated init(
        content: Content,
        splitsOnExistingFrame: Bool = false,
        transform: @escaping @MainActor (inout ModifierContext) -> Void
    ) {
        self.content = content
        self.splitsOnExistingFrame = splitsOnExistingFrame
        self.transform = transform
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if splitsOnExistingFrame, modifiers.frame != nil {
            // Preserve chained `.frame(...)` modifiers (e.g. `.frame(maxWidth: 720, alignment: .leading).frame(maxWidth: .infinity)`)
            // by materializing the outer frame onto a transparent `.group` container and reconciling
            // the inner frame on a fresh ModifierContext.
            var outerProps = WidgetProperties()
            modifiers.applying(to: &outerProps, environment: environment)
            _ = reconciler.upsertWidget(
                on: node,
                descriptor: WidgetDescriptor(kind: .group, properties: outerProps)
            )
            var innerModifiers = ModifierContext()
            transform(&innerModifiers)
            let childIdentity = node.identity.appending(.slot(0))
            let existing = node.childrenByIdentity[childIdentity]
            let childNode = reconciler.reconcile(
                view: content,
                existing: existing,
                identity: childIdentity,
                environment: environment,
                modifiers: innerModifiers,
                parent: node
            )
            reconciler.attachChildren([childNode], to: node)
            return
        }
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

/// `.animation(_:value:)`: animates the changes of an update in which `value` changed, and
/// only those. The first render and updates that leave `value` alone are not animated, as in
/// SwiftUI, so a view with a `.transition` does not play it when it first appears.
public struct ValueAnimationModifierView<Content: View, Value: Equatable>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let animation: Animation?
    nonisolated(unsafe) let value: Value

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let previous = node.previousObservedValue as? Value
        node.previousObservedValue = value
        var nextModifiers = modifiers
        if let previous, previous != value {
            nextModifiers.animationName = animation?.name
        }
        let childIdentity = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childIdentity],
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

    nonisolated(unsafe) let content: Content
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

    nonisolated(unsafe) let content: Content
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

    nonisolated(unsafe) let content: Content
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
        if !reconciler.isMeasurementProbe && !node.hasAppeared {
            node.hasAppeared = true
            action()
        }
    }
}

public struct OnDisappearView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let action: (@MainActor () -> Void)?

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        node.onDisappear = reconciler.isMeasurementProbe ? nil : action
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
    }
}

public struct OnChangeView<Content: View, Value: Equatable>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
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

        guard !reconciler.isMeasurementProbe else { return }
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

// MARK: - View Extension Modifiers

public extension View {
    func padding(_ insets: EdgeInsets) -> ModifierView<Self> {
        ModifierView(content: self) {
            // Modifiers apply outermost first: a background already set wraps this padding.
            let insideBackground = $0.backgroundColor != nil
            // Likewise a fixed-size frame already set is outside this padding.
            let insideFrame = $0.frame?.width != nil || $0.frame?.height != nil
            if let outer = $0.padding,
               ($0.paddingInsideBackground ?? false) == insideBackground,
               ($0.paddingInsideFrame ?? false) == insideFrame {
                // Paddings with nothing drawn between them nest, so their insets add up:
                // .padding(.horizontal, 12).padding(.vertical, 8) pads on all four sides.
                $0.padding = EdgeInsets(
                    top: outer.top + insets.top,
                    leading: outer.leading + insets.leading,
                    bottom: outer.bottom + insets.bottom,
                    trailing: outer.trailing + insets.trailing
                )
            } else {
                $0.padding = insets
            }
            $0.paddingInsideBackground = insideBackground
            $0.paddingInsideFrame = insideFrame
        }
    }

    func padding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> ModifierView<Self> {
        padding(EdgeInsets(edges: edges, length: length ?? 16))
    }

    func padding(_ length: CGFloat) -> ModifierView<Self> {
        padding(.all, length)
    }

    func frame(
        width: CGFloat? = nil,
        height: CGFloat? = nil,
        alignment: Alignment = .center
    ) -> ModifierView<Self> {
        ModifierView(content: self, splitsOnExistingFrame: true) {
            $0.frame = FrameConstraints(
                width: width.map(Double.init),
                height: height.map(Double.init),
                alignment: alignment
            )
        }
    }

    func frame(
        minWidth: CGFloat? = nil,
        idealWidth: CGFloat? = nil,
        maxWidth: CGFloat? = nil,
        minHeight: CGFloat? = nil,
        idealHeight: CGFloat? = nil,
        maxHeight: CGFloat? = nil,
        alignment: Alignment = .center
    ) -> ModifierView<Self> {
        ModifierView(content: self, splitsOnExistingFrame: true) {
            $0.frame = FrameConstraints(
                minWidth: minWidth.map(Double.init),
                idealWidth: idealWidth.map(Double.init),
                maxWidth: maxWidth.map(Double.init),
                minHeight: minHeight.map(Double.init),
                idealHeight: idealHeight.map(Double.init),
                maxHeight: maxHeight.map(Double.init),
                alignment: alignment
            )
        }
    }

    func font(_ font: Font?) -> ModifierView<Self> {
        ModifierView(content: self) { ctx in
            if var resolved = font {
                if resolved.design == .default, let inheritedDesign = ctx.font?.design, inheritedDesign != .default {
                    resolved.design = inheritedDesign
                }
                ctx.font = resolved
            } else {
                ctx.font = nil
            }
        }
    }

    func foregroundColor(_ color: Color?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.foregroundColor = color?.value }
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

    func environment<T: AnyObject>(_ object: T?) -> EnvironmentModifierView<Self> {
        EnvironmentModifierView(content: self) { env in
            env[T.self] = object
        }
    }

    nonisolated func navigationTitle(_ title: String) -> ModifierView<Self> {
        ModifierView(content: self) { $0.navigationTitle = title }
    }

    func navigationTitle(_ titleKey: LocalizedStringKey) -> ModifierView<Self> {
        navigationTitle(titleKey.stringValue)
    }

    nonisolated func navigationTitle(_ title: Text) -> ModifierView<Self> {
        navigationTitle(title.content)
    }

    nonisolated func accessibilityShowsLargeContentViewer() -> Self {
        self
    }

    nonisolated func accessibilityShowsLargeContentViewer<V: View>(
        @ViewBuilder _ largeContentView: () -> V
    ) -> Self {
        _ = largeContentView
        return self
    }

    nonisolated func dynamicTypeSize(_ size: DynamicTypeSize) -> EnvironmentModifierView<Self> {
        EnvironmentModifierView(content: self) { env in
            env.dynamicTypeSize = size
        }
    }

    nonisolated func dynamicTypeSize<T: RangeExpression>(
        _ range: T
    ) -> EnvironmentModifierView<Self> where T.Bound == DynamicTypeSize {
        nonisolated(unsafe) let allowed = range
        return EnvironmentModifierView(content: self) { env in
            let current = env.dynamicTypeSize
            if !allowed.contains(current) {
                if let clamped = DynamicTypeSize.allCases.last(where: { allowed.contains($0) && $0 < current })
                    ?? DynamicTypeSize.allCases.first(where: { allowed.contains($0) }) {
                    env.dynamicTypeSize = clamped
                }
            }
        }
    }

    func keyboardShortcut(_ key: KeyEquivalent, modifiers: EventModifiers = .command) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.keyboardShortcut = KeyboardShortcutDescriptor(key: String(key.character), modifiers: modifiers)
        }
    }

    func accessibilityLabel(_ label: String) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityLabel = label }
    }

    func accessibilityLabel(_ labelKey: LocalizedStringKey) -> ModifierView<Self> {
        accessibilityLabel(labelKey.stringValue)
    }

    nonisolated func help(_ text: String) -> ModifierView<Self> {
        ModifierView(content: self) { $0.helpText = text }
    }

    func id<ID: Hashable>(_ id: ID) -> ExplicitIDView<Self, ID> {
        ExplicitIDView(content: self, explicitID: id)
    }

    func onAppear(perform action: @escaping @MainActor () -> Void) -> OnAppearView<Self> {
        OnAppearView(content: self, action: action)
    }

    func onDisappear(perform action: (@MainActor () -> Void)? = nil) -> OnDisappearView<Self> {
        OnDisappearView(content: self, action: action)
    }

    func preferredColorScheme(_ colorScheme: ColorScheme?) -> EnvironmentModifierView<Self> {
        EnvironmentModifierView(content: self) { env in
            if let colorScheme {
                env.colorScheme = colorScheme
            }
        }
    }

    func onChange<V: Equatable>(
        of value: V,
        _ action: @escaping @MainActor (_ oldValue: V, _ newValue: V) -> Void
    ) -> OnChangeView<Self, V> {
        OnChangeView(content: self, value: value, action: action)
    }
}
