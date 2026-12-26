// Core SwiftUI-compatible modifiers, environment injection, lifecycle hooks,
// identity overrides, keyboard shortcuts, and sheet/alert presentations.

// MARK: - Modifier Wrapper Views

public struct ModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let transform: @MainActor (inout ModifierContext) -> Void

    nonisolated init(
        content: Content,
        transform: @escaping @MainActor (inout ModifierContext) -> Void
    ) {
        self.content = content
        self.transform = transform
    }

    // These are on their own so that what they need isn't on the stack while the views inside are made.

    /// Whether a frame with a guide of the app's, or a fixed ratio, shows the content in a way of its own.
    @inline(never)
    private func showsOtherwise(
        _ own: ModifierContext, into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) -> Bool {
        let childIdentity = node.identity.appending(.slot(0))

        if let frame = own.frame, frame.alignment.isCustom {
            _GuidedFrame(content: content, frame: frame)
                .reconciled(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return true
        }

        if let ratio = own.aspectRatio, own.aspectRatioContentMode != "fill", reconciler.backend.boxesFixedRatios {
            var props = WidgetProperties()
            modifiers.applying(to: &props, environment: environment)
            props.gestureKind = "ratio"
            props.aspectRatio = ratio
            _ = reconciler.upsertWidget(on: node, descriptor: WidgetDescriptor(kind: .group, properties: props))
            reconciler.attachChildren([reconciler.reconcile(
                view: content, existing: node.childrenByIdentity[childIdentity], identity: childIdentity,
                environment: environment, modifiers: ModifierContext(), parent: node
            )], to: node)
            return true
        }
        return false
    }

    /// Shows the box of the modifiers outside this one, and returns the others.
    @inline(never)
    private func showBox(
        on node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) -> ModifierContext {
        // The modifiers outside this one draw or size a box of their own, which one widget
        // cannot also do for this one: `.background(.red).padding(4).background(.blue)`.
        let (box, rest) = modifiers.splitForBox()
        var props = WidgetProperties()
        box.applying(to: &props, environment: environment)
        props.font = nil
        props.foregroundColor = nil
        _ = reconciler.upsertWidget(on: node, descriptor: WidgetDescriptor(kind: .group, properties: props))
        return rest
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var own = ModifierContext()
        transform(&own)
        let childIdentity = node.identity.appending(.slot(0))
        if own.frame?.alignment.isCustom == true || own.aspectRatio != nil,
           showsOtherwise(own, into: node, reconciler: reconciler, environment: environment, modifiers: modifiers) { return }

        var inner = modifiers
        let framesRatio = own.aspectRatio != nil && own.aspectRatioContentMode != "fill" && modifiers.frame?.width != nil
            && modifiers.frame?.height != nil && reconciler.backend.boxesFramesOfRatios
        let needsBox = framesRatio || modifiers.needsOwnBox(around: own, hugging: (content as? any _HuggingContent)?._hugsContent == true)
        if needsBox {
            inner = showBox(on: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
        } else {
            reconciler.releaseWidget(of: node)
        }
        let outer = inner
        transform(&inner)
        inner.accumulate(own, over: outer)

        var childEnvironment = environment
        childEnvironment.inheritStyles(set: own, resolved: inner)
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childIdentity],
            identity: childIdentity,
            environment: childEnvironment,
            modifiers: inner,
            parent: node
        )
        if needsBox {
            reconciler.attachChildren([childNode], to: node)
        } else {
            reconciler.replaceChildren(of: node, with: [childNode])
        }
    }
}

extension ModifierView: _HuggingContent {
    var _hugsContent: Bool {
        guard let content = content as? any _HuggingContent, content._hugsContent else { return false }
        var own = ModifierContext()
        transform(&own)
        return own.frame == nil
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
        let previous = node.hasObservedValue ? node.previousObservedValue as? Value : nil
        node.hasObservedValue = true
        node.previousObservedValue = value
        var nextModifiers = modifiers
        var transaction = reconciler.transaction
        if let previous, previous != value, !transaction.disablesAnimations {
            nextModifiers.animationName = animation?.name
            transaction.animation = animation
        }
        reconciler.updating(with: transaction) {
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
        var environment = environment, modifiers = modifiers
        if let targets = environment.scrollTargets.forRows {
            modifiers.positionSources = (modifiers.positionSources ?? []) + [targets.source(for: AnyHashableSendable(explicitID))]
            environment.scrollTargets.forRows = nil
        }
        let existing = node.childrenByIdentity[childIdentity]
        let childNode: ViewNode
        let visibility = environment.scrollTargets.visibilityForRows
        if visibility.isEmpty {
            childNode = reconciler.reconcile(
                view: content, existing: existing, identity: childIdentity,
                environment: environment, modifiers: modifiers, parent: node
            )
        } else {
            environment.scrollTargets.visibilityForRows = []
            childNode = reconciler.reconcile(
                view: _VisibilityTarget(content: content, id: AnyHashableSendable(explicitID), observers: visibility),
                existing: existing, identity: childIdentity, environment: environment, modifiers: modifiers, parent: node
            )
        }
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
        if !reconciler.isMeasurementProbe, !environment.isPageCovered, !node.hasAppeared {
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
        node.onDisappear = reconciler.isMeasurementProbe || environment.isPageCovered ? nil : action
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

public struct OnOpenURLView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let action: @MainActor (URL) -> Void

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
        if !reconciler.isMeasurementProbe {
            let key = node.nodeID
            TepPlatformIncomingURLCenter.shared.setHandler(forKey: key, action)
            node.onDisappear = {
                TepPlatformIncomingURLCenter.shared.removeHandler(forKey: key)
            }
        } else {
            node.onDisappear = nil
        }
    }
}

public struct OnChangeView<Content: View, Value: Equatable>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let value: Value
    var initial = false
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
        if node.hasObservedValue, let previous = node.previousObservedValue as? Value {
            if previous != value {
                node.previousObservedValue = value
                action(previous, value)
            }
        } else {
            node.hasObservedValue = true
            node.previousObservedValue = value
            if initial { action(value, value) }
        }
    }
}

extension FrameConstraints {
    /// Whether the padding of what is in this frame is part of the frame's size, fixed or least.
    var countsPadding: Bool { width != nil || height != nil || (minWidth ?? 0) > 0 || (minHeight ?? 0) > 0 }
}

// MARK: - View Extension Modifiers

public extension View {
    func padding(_ insets: EdgeInsets) -> ModifierView<Self> {
        ModifierView(content: self) {
            // Modifiers apply outermost first: a background already set wraps this padding.
            let insideBackground = $0.backgroundColor != nil
            // Likewise a frame with a size already set is outside this padding.
            let insideFrame = $0.frame?.countsPadding == true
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
        ModifierView(content: self) {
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
        ModifierView(content: self) {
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
            // Writing through a key path reads the old value first, which here is the window's.
            if keyPath == \EnvironmentValues.viewportSize, let size = value as? CGSize {
                env.viewportSize = size
            } else {
                env[keyPath: keyPath] = value
            }
        }
    }

    func environment<T: AnyObject>(_ object: T?) -> EnvironmentModifierView<Self> {
        EnvironmentModifierView(content: self) { env in
            env[T.self] = object
        }
    }

    @_disfavoredOverload
    nonisolated func navigationTitle(_ title: String) -> ModifierView<Self> {
        ModifierView(content: self) { $0.navigationTitle = title }
    }

    nonisolated func navigationTitle(_ titleKey: LocalizedStringKey) -> ModifierView<Self> {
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

    @_disfavoredOverload
    func accessibilityLabel(_ label: String) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityLabel = label }
    }

    func accessibilityLabel(_ labelKey: LocalizedStringKey) -> ModifierView<Self> {
        accessibilityLabel(labelKey.stringValue)
    }

    @_disfavoredOverload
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
