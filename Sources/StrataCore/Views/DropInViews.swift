import Foundation

// Drop-in SwiftUI baseline views, controls, shapes, and containers for easing migration
// of existing SwiftUI apps to Windows (WinUI 3), Linux (GTK4 + libadwaita), and Android (Compose).

// MARK: - SecureField & TextEditor

public struct SecureField: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let placeholder: String
    private let text: Binding<String>

    public init(_ placeholder: String, text: Binding<String>) {
        self.placeholder = placeholder
        self.text = text
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.placeholder = placeholder
        props.text = text.wrappedValue
        modifiers.applying(to: &props, environment: environment)
        let binding = text
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .secureField, properties: props),
            textChanged: { binding.wrappedValue = $0 },
            focusChanged: modifiers.focusChanged
        )
    }
}

public struct TextEditor: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private let text: Binding<String>

    public init(text: Binding<String>) {
        self.text = text
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.text = text.wrappedValue
        modifiers.applying(to: &props, environment: environment)
        let binding = text
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .textEditor, properties: props),
            textChanged: { binding.wrappedValue = $0 }
        )
    }
}

// MARK: - Slider & Stepper

public struct Slider: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private let value: Binding<Double>
    public let bounds: ClosedRange<Double>
    public let step: Double?

    public init(
        value: Binding<Double>,
        in bounds: ClosedRange<Double> = 0...1,
        step: Double? = nil
    ) {
        self.value = value
        self.bounds = bounds
        self.step = step
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.doubleValue = value.wrappedValue
        props.rangeLower = bounds.lowerBound
        props.rangeUpper = bounds.upperBound
        props.stepValue = step
        modifiers.applying(to: &props, environment: environment)
        let binding = value
        let range = bounds
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .slider, properties: props),
            doubleChanged: { newValue in
                binding.wrappedValue = min(max(newValue, range.lowerBound), range.upperBound)
            }
        )
    }
}

public struct Stepper: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    private let getter: @MainActor () -> Double
    private let setter: @MainActor (Double) -> Void
    public let rangeLower: Double?
    public let rangeUpper: Double?
    public let step: Double

    public init(
        _ title: String,
        value: Binding<Int>,
        in bounds: ClosedRange<Int>? = nil,
        step: Int = 1
    ) {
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
    }

    public init(
        _ title: String,
        value: Binding<Double>,
        in bounds: ClosedRange<Double>? = nil,
        step: Double = 1.0
    ) {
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
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = title
        props.doubleValue = getter()
        props.rangeLower = rangeLower
        props.rangeUpper = rangeUpper
        props.stepValue = step
        modifiers.applying(to: &props, environment: environment)
        let setFn = setter
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .stepper, properties: props),
            doubleChanged: { setFn($0) }
        )
    }
}

// MARK: - Link & Menu

public struct Link: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    public let destination: URL

    public init(_ title: String, destination: URL) {
        self.title = title
        self.destination = destination
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = title
        props.urlString = destination.absoluteString
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .link, properties: props)
        )
    }
}

public struct Menu<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    public let systemImage: String?
    public let content: Content

    public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = nil
        self.content = content()
    }

    public init(_ title: String, systemImage: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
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
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .menu, properties: props)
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

// MARK: - Form, DisclosureGroup, GroupBox, NavigationLink

public struct Form<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .form, properties: props)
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

public struct DisclosureGroup<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    private let isExpandedBinding: Binding<Bool>?
    public let content: Content

    public init(_ title: String, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.title = title
        self.isExpandedBinding = isExpanded
        self.content = content()
    }

    public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.isExpandedBinding = nil
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let expanded = isExpandedBinding?.wrappedValue ?? true
        var props = WidgetProperties()
        props.title = title
        props.isExpanded = expanded
        modifiers.applying(to: &props, environment: environment)
        let binding = isExpandedBinding
        let boolHandler: (@MainActor (Bool) -> Void)? = if let binding {
            { @MainActor newValue in binding.wrappedValue = newValue }
        } else {
            nil
        }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .disclosureGroup, properties: props),
            boolChanged: boolHandler
        )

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
            reconciler.attachChildren([childNode], to: node)
        } else {
            reconciler.attachChildren([], to: node)
        }
    }
}

public struct GroupBox<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String?
    public let content: Content

    public init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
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
        reconciler.attachChildren([childNode], to: node)
    }
}

public struct NavigationLink<LabelView: View, Destination: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String?
    private let label: LabelView?
    public let destination: Destination

    public init(
        @ViewBuilder destination: () -> Destination,
        @ViewBuilder label: () -> LabelView
    ) {
        self.title = nil
        self.label = label()
        self.destination = destination()
    }

    public init(
        _ title: String,
        @ViewBuilder destination: () -> Destination
    ) where LabelView == Text {
        self.title = title
        self.label = nil
        self.destination = destination()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = title
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .navigationLink, properties: props)
        )
        if let label {
            let childID = node.identity.appending(.slot(0))
            let childNode = reconciler.reconcile(
                view: label,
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

// MARK: - Lazy Stacks & Grid

public struct LazyVStack<Content: View>: View {
    public let alignment: HorizontalAlignment
    public let spacing: Double?
    public let content: Content

    public init(
        alignment: HorizontalAlignment = .center,
        spacing: Double? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: alignment, spacing: spacing) { content }
    }
}

public struct LazyHStack<Content: View>: View {
    public let alignment: VerticalAlignment
    public let spacing: Double?
    public let content: Content

    public init(
        alignment: VerticalAlignment = .center,
        spacing: Double? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        HStack(alignment: alignment, spacing: spacing) { content }
    }
}

public struct Grid<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let alignment: Alignment
    public let horizontalSpacing: Double?
    public let verticalSpacing: Double?
    public let content: Content

    public init(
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
    public let content: Content

    public init(alignment: VerticalAlignment? = nil, @ViewBuilder content: () -> Content) {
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

public protocol Shape: View {
    var shapeKind: String { get }
    var shapeCornerRadius: Double? { get }
}

public struct FilledShapeView<S: Shape>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let shape: S
    public let fillColor: ColorValue

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.shapeKind = shape.shapeKind
        props.cornerRadius = shape.shapeCornerRadius
        props.color = fillColor
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .shape, properties: props)
        )
    }
}

public extension Shape {
    func fill(_ color: Color) -> FilledShapeView<Self> {
        FilledShapeView(shape: self, fillColor: color.value)
    }
}

public struct Rectangle: Shape, _BuiltinView, Equatable, Sendable {
    public typealias Body = Never
    public var body: Never { fatalError() }
    public var shapeKind: String { "rectangle" }
    public var shapeCornerRadius: Double? { nil }

    public init() {}

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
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
    public let cornerRadius: Double
    public var shapeKind: String { "roundedRectangle" }
    public var shapeCornerRadius: Double? { cornerRadius }

    public init(cornerRadius: Double) {
        self.cornerRadius = cornerRadius
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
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
    public var shapeKind: String { "circle" }
    public var shapeCornerRadius: Double? { 9999 }

    public init() {}

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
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
    public var shapeKind: String { "capsule" }
    public var shapeCornerRadius: Double? { 9999 }

    public init() {}

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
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

// MARK: - ContentUnavailableView, GeometryReader, ViewThatFits

public struct ContentUnavailableView: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    public let systemImage: String
    public let descriptionText: String?

    public init(_ title: String, systemImage: String, description: Text? = nil) {
        self.title = title
        self.systemImage = systemImage
        self.descriptionText = description?.content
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
    }
}

public struct GeometryProxy: Equatable, Sendable {
    public let size: LayoutSize

    public init(size: LayoutSize = LayoutSize(width: 800, height: 600)) {
        self.size = size
    }
}

public struct GeometryReader<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private let content: @MainActor (GeometryProxy) -> Content

    public init(@ViewBuilder content: @escaping @MainActor (GeometryProxy) -> Content) {
        self.content = content
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let proxy = GeometryProxy(
            size: LayoutSize(
                width: modifiers.frame?.width ?? 800,
                height: modifiers.frame?.height ?? 600
            )
        )
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content(proxy),
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public struct ViewThatFits<Content: View>: View {
    public let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        Group { content }
    }
}
