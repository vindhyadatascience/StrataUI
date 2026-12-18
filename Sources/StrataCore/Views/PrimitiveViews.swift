// Core SwiftUI-compatible leaf and interactive primitive views.

// MARK: - Text

public struct Text: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let content: String

    public init(_ content: String) {
        self.content = content
    }

    public init<S: StringProtocol>(_ content: S) {
        self.content = String(content)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.text = content
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .text, properties: props)
        )
    }
}

// MARK: - Button

public enum ButtonRole: String, Equatable, Hashable, Sendable {
    case destructive
    case cancel
}

public struct Button<LabelView: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String?
    public let systemImage: String?
    public let role: ButtonRole?
    public let action: @MainActor () -> Void
    private let customLabel: LabelView?

    public init(
        role: ButtonRole? = nil,
        action: @escaping @MainActor () -> Void,
        @ViewBuilder label: () -> LabelView
    ) {
        self.title = nil
        self.systemImage = nil
        self.role = role
        self.action = action
        self.customLabel = label()
    }

    public init(
        _ title: String,
        role: ButtonRole? = nil,
        action: @escaping @MainActor () -> Void
    ) where LabelView == Text {
        self.title = title
        self.systemImage = nil
        self.role = role
        self.action = action
        self.customLabel = nil
    }

    public init(
        _ title: String,
        systemImage: String,
        role: ButtonRole? = nil,
        action: @escaping @MainActor () -> Void
    ) where LabelView == StrataCore.Label {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.action = action
        self.customLabel = nil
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
        props.buttonRole = role?.rawValue
        modifiers.applying(to: &props, environment: environment)
        let isDisabled = props.isDisabled ?? false
        let actionClosure = action
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .button, properties: props),
            action: isDisabled ? nil : actionClosure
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

// MARK: - Toggle

public struct Toggle: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    private let isOn: Binding<Bool>

    public init(_ title: String, isOn: Binding<Bool>) {
        self.title = title
        self.isOn = isOn
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = title
        props.isOn = isOn.wrappedValue
        modifiers.applying(to: &props, environment: environment)
        let binding = isOn
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .toggle, properties: props),
            boolChanged: { newValue in
                binding.wrappedValue = newValue
            }
        )
    }
}

// MARK: - TextField

public struct TextField: _BuiltinView {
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
            descriptor: WidgetDescriptor(kind: .textField, properties: props),
            textChanged: { newValue in
                binding.wrappedValue = newValue
            },
            focusChanged: modifiers.focusChanged
        )
    }
}

// MARK: - Picker

public struct Picker<SelectionValue: Hashable>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    public let options: [(label: String, value: SelectionValue)]
    private let selection: Binding<SelectionValue>

    public init(
        _ title: String,
        selection: Binding<SelectionValue>,
        options: [(label: String, value: SelectionValue)]
    ) {
        self.title = title
        self.selection = selection
        self.options = options
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = title
        props.options = options.map(\.label)
        props.selectedIndex = options.firstIndex(where: { $0.value == selection.wrappedValue })
        modifiers.applying(to: &props, environment: environment)
        let opts = options
        let binding = selection
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .picker, properties: props),
            selectionChanged: { idx in
                if idx >= 0 && idx < opts.count {
                    binding.wrappedValue = opts[idx].value
                }
            }
        )
    }
}

// MARK: - Image & Label

public struct Image: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let systemName: String

    public init(systemName: String) {
        self.systemName = systemName
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.systemImage = systemName
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .image, properties: props)
        )
    }
}

public struct Label: View {
    public let title: String
    public let systemImage: String

    public init(_ title: String, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    public var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
            Text(title)
        }
    }
}

// MARK: - ProgressView, Divider, Spacer, Color

public struct ProgressView: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String?

    public init(_ title: String? = nil) {
        self.title = title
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
            descriptor: WidgetDescriptor(kind: .progress, properties: props)
        )
    }
}

public struct Divider: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public init() {}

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
            descriptor: WidgetDescriptor(kind: .divider, properties: props)
        )
    }
}

public struct Spacer: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let minLength: Double?

    public init(minLength: Double? = nil) {
        self.minLength = minLength
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.minLength = minLength
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .spacer, properties: props)
        )
    }
}

public struct Color: _BuiltinView, Equatable, Hashable, Sendable {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let value: ColorValue

    public init(_ value: ColorValue) {
        self.value = value
    }

    public init(red: Double, green: Double, blue: Double, opacity: Double = 1.0) {
        self.value = .rgba(red: red, green: green, blue: blue, opacity: opacity)
    }

    public static let primary = Color(.primary)
    public static let secondary = Color(.secondary)
    public static let accentColor = Color(.accentColor)
    public static let clear = Color(.clear)
    public static let red = Color(.red)
    public static let green = Color(.green)
    public static let blue = Color(.blue)
    public static let orange = Color(.orange)
    public static let yellow = Color(.yellow)
    public static let purple = Color(.purple)
    public static let gray = Color(.gray)
    public static let white = Color(.white)
    public static let black = Color(.black)

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.color = value
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .color, properties: props)
        )
    }
}
