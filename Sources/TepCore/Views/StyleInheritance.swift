// How modifiers nest: which ones a container passes to its descendants, when two in a chain need
// a box each, and custom control styles.

/// Text and control styles set on a container for everything inside it. Font, foreground and tint
/// have environment values of their own.
struct _InheritedStyles {
    var buttonStyleName: String?
    var menuStyleName: String?
    var customButtonStyle: _CustomButtonStyle?
    var customPrimitiveButtonStyle: _CustomPrimitiveButtonStyle?
    var controlSize: ControlSize?
    var submitLabel: SubmitLabel?
    var hidesFocusEffect: Bool?
    var submitActions: [_SubmitAction]?
    var isTextSelectable: Bool?
    var scrollDismissesKeyboard: ScrollDismissesKeyboardMode?
    var scrollDisabled: Bool?
    var scrollAnchors = _ScrollAnchors()
    var scrollSnap: String?
    var textContentType: String?
    var toggleStyleName: String?
    var customToggleStyle: _CustomToggleStyle?
    var textFieldStyleName: String?
    var hasCapsuleFields = false
    var pickerStyleName: String?
    /// They change the fonts that are set inside too.
    var fontWidth: Font.Width?
    var fontDesign: Font.Design?
    var isBold: Bool?
    var isItalic: Bool?
    var isMonospacedDigit: Bool?
    var isUnderlined: Bool?
    var isStruckThrough: Bool?
    var baselineOffset: Double?
    var lineLimit: Int?
    var truncationMode: Text.TruncationMode?
    var minimumScaleFactor: Double?
    var lineSpacing: Double?
    var tracking: Double?
    var textCase: Text.Case??
    var labelsHidden: Bool?
    var textAlignment: TextAlignment?
    var labelStyle: _LabelStyleBox?
    var allowsHitTesting: Bool?
    var autocorrectionDisabled: Bool?
    var redactionReasons: RedactionReasons = []
    var isPrivacySensitive = false
    var symbolVariants: SymbolVariants?
    var imageScale: Image.Scale?
    var buttonBorderShape: String?
    /// For scroll views.
    var contentMargins: EdgeInsets?

    /// Whether the button style is more than a label: one with a bezel, or the app's own.
    var drawsButtons: Bool {
        customButtonStyle != nil || customPrimitiveButtonStyle.map { !($0.style is LinkButtonStyle) } == true
            || ["bordered", "borderedProminent", "glass", "glassProminent"].contains(buttonStyleName)
    }

    /// A capsule is a style of its own for the hosts.
    private func shapeField(_ properties: inout WidgetProperties) {
        if hasCapsuleFields, properties.textFieldStyleName != "plain" { properties.textFieldStyleName = "capsule" }
    }

    /// Fills in what the widget does not set itself.
    func apply(to descriptor: inout WidgetDescriptor) {
        func fill<T>(_ value: T?, _ property: WritableKeyPath<WidgetProperties, T?>) {
            if let value, descriptor.properties[keyPath: property] == nil {
                descriptor.properties[keyPath: property] = value
            }
        }
        fill(allowsHitTesting, \.allowsHitTesting)
        applyToContent(of: &descriptor)
        switch descriptor.kind {
        case .button:
            fill(buttonStyleName, \.buttonStyleName)
            fill(controlSize, \.controlSize)
        case .menu:
            if menuStyleName == "borderlessButton" {
                descriptor.properties.buttonStyleName = "borderless"
            } else {
                fill(buttonStyleName, \.buttonStyleName)
            }
        case .toggle:
            fill(toggleStyleName, \.toggleStyleName)
            fill(labelsHidden, \.labelsHidden)
        case .stepper, .datePicker, .slider, .colorPicker:
            fill(labelsHidden, \.labelsHidden)
        case .textField:
            fill(textFieldStyleName, \.textFieldStyleName)
            fill(autocorrectionDisabled, \.autocorrectionDisabled)
            fill(submitLabel, \.submitLabel)
            fill(textContentType, \.textContentType)
            shapeField(&descriptor.properties)
        case .secureField:
            fill(textFieldStyleName, \.textFieldStyleName)
            shapeField(&descriptor.properties)
            fill(submitLabel, \.submitLabel)
            fill(textContentType, \.textContentType)
        case .scrollView, .list, .form:
            fill(scrollDismissesKeyboard, \.scrollDismissesKeyboard)
            fill(scrollDisabled, \.scrollDisabled)
        case .table:
            fill(scrollDisabled, \.scrollDisabled)
        case .picker:
            fill(pickerStyleName, \.pickerStyleName)
            fill(labelsHidden, \.labelsHidden)
        case .text:
            fill(isBold, \.isBold)
            fill(isItalic, \.isItalic)
            fill(isMonospacedDigit, \.isMonospacedDigit)
            fill(lineLimit, \.lineLimit)
            fill(truncationMode, \.truncationMode)
            fill(isTextSelectable, \.isTextSelectable)
            fill(minimumScaleFactor, \.minimumScaleFactor)
            fill(lineSpacing, \.lineSpacing)
            fill(tracking, \.tracking)
            fill(textAlignment, \.textAlignment)
        default:
            break
        }
    }
}

/// The `_InheritedStyles` in an environment, in a shared, copy-on-write box as in `ModifierContext`: every view on
/// the way down has environments on the stack, and a Windows thread has 1 MB of that.
@dynamicMemberLookup
struct _SharedStyles: _ComparedInput {
    private final class Storage {
        var values: _InheritedStyles
        init(_ values: _InheritedStyles) { self.values = values }
    }

    private var storage: Storage?
    nonisolated(unsafe) private static let empty = _InheritedStyles()

    subscript<T>(dynamicMember keyPath: WritableKeyPath<_InheritedStyles, T>) -> T {
        get { (storage?.values ?? Self.empty)[keyPath: keyPath] }
        set {
            if storage == nil || !isKnownUniquelyReferenced(&storage) { storage = Storage(storage?.values ?? Self.empty) }
            storage?.values[keyPath: keyPath] = newValue
        }
    }

    subscript<T>(dynamicMember keyPath: KeyPath<_InheritedStyles, T>) -> T { (storage?.values ?? Self.empty)[keyPath: keyPath] }

    @MainActor
    func apply(to descriptor: inout WidgetDescriptor) { (storage?.values ?? Self.empty).apply(to: &descriptor) }

    func isSameInput(as other: Self) -> Bool {
        storage === other.storage || SameInputs.areSame(storage?.values ?? Self.empty, other.storage?.values ?? Self.empty)
    }
}

extension EnvironmentValues {
    /// Passes the styles a modifier sets (`own`, with their final values in `resolved`) down.
    mutating func inheritStyles(set own: ModifierContext, resolved: ModifierContext) {
        if own.font != nil { font = resolved.font }
        if own.foregroundColor != nil {
            let outerLevels = foregroundLevels
            foregroundColor = own.foregroundColor
            foregroundPaint = own.foregroundPaint
            if let levels = own.foregroundLevels { foregroundLevels = levels.map { $0.leveled(outerLevels) } }
        }
        if own.buttonStyleName != nil {
            inheritedStyles.buttonStyleName = own.buttonStyleName
            inheritedStyles.customButtonStyle = own.customButtonStyle
            inheritedStyles.customPrimitiveButtonStyle = own.customPrimitiveButtonStyle
        }
        if let value = own.menuStyleName { inheritedStyles.menuStyleName = value }
        if own.toggleStyleName != nil {
            inheritedStyles.toggleStyleName = own.toggleStyleName
            inheritedStyles.customToggleStyle = own.customToggleStyle
        }
        if let value = own.submitLabel { inheritedStyles.submitLabel = value }
        if let value = own.isTextSelectable { inheritedStyles.isTextSelectable = value }
        if let value = own.scrollDismissesKeyboard { inheritedStyles.scrollDismissesKeyboard = value }
        if let value = own.scrollDisabled { inheritedStyles.scrollDisabled = value }
        if own.scrollAnchor != nil || own.scrollAnchorRoles != nil { inheritedStyles.scrollAnchors.apply(own) }
        if let value = own.scrollSnap { inheritedStyles.scrollSnap = value }
        if let value = own.textContentType { inheritedStyles.textContentType = value }
        if let value = own.controlSize { inheritedStyles.controlSize = value }
        if let value = own.textFieldStyleName { inheritedStyles.textFieldStyleName = value }
        if let value = own.pickerStyleName { inheritedStyles.pickerStyleName = value }
        if let value = own.isBold { inheritedStyles.isBold = value }
        if let value = own.isItalic { inheritedStyles.isItalic = value }
        if let value = own.isMonospacedDigit { inheritedStyles.isMonospacedDigit = value }
        if let value = own.isUnderlined { inheritedStyles.isUnderlined = value }
        if let value = own.isStruckThrough { inheritedStyles.isStruckThrough = value }
        if let value = own.baselineOffset { inheritedStyles.baselineOffset = value }
        if let value = own.lineLimit { inheritedStyles.lineLimit = value }
        if let value = own.minimumScaleFactor { inheritedStyles.minimumScaleFactor = value }
        if let value = own.truncationMode { inheritedStyles.truncationMode = value }
        if let value = own.lineSpacing { inheritedStyles.lineSpacing = value }
        if let value = own.tracking { inheritedStyles.tracking = value }
        if let value = own.labelsHidden { inheritedStyles.labelsHidden = value }
        if let value = own.textCase { inheritedStyles.textCase = .some(value) }
        if let value = own.textAlignment { inheritedStyles.textAlignment = value }
        if let value = own.allowsHitTesting { inheritedStyles.allowsHitTesting = value }
        if let value = own.autocorrectionDisabled { inheritedStyles.autocorrectionDisabled = value }
    }
}

/// Views as large as what they show, which a larger frame around them does not stretch.
@MainActor
protocol _HuggingContent {
    var _hugsContent: Bool { get }
}

extension Text: _HuggingContent {
    var _hugsContent: Bool { true }
}

extension ModifierContext {
    /// Effects that add up instead of replacing the ones outside them.
    mutating func accumulate(_ own: ModifierContext, over outer: ModifierContext) {
        if let value = own.opacity, let outer = outer.opacity { self.opacity = value * outer }
        if let value = own.offsetX, let outer = outer.offsetX { self.offsetX = value + outer }
        if let value = own.shiftX, let outer = outer.shiftX { self.shiftX = value + outer }
        if let value = own.shiftY, let outer = outer.shiftY { self.shiftY = value + outer }
        if let value = own.offsetY, let outer = outer.offsetY { self.offsetY = value + outer }
        if let value = own.colorEffects, let outer = outer.colorEffects { self.colorEffects = value + outer }
    }
}

// Not on `Values`: a debug build copies all of it, 2 KB, to the stack for each property read.
extension ModifierContext {
    /// Whether these modifiers, which come after `own` in the chain and so are outside it, must
    /// be drawn by a widget of their own. One widget has one background, padding, frame, border,
    /// corner radius and shadow, in a fixed order.
    func needsOwnBox(around own: Self, hugging: Bool) -> Bool {
        if own.frame != nil, self.frame != nil { return true }
        if own.backgroundColor != nil {
            if self.backgroundColor != nil { return true }
            // A frame around a colored label does not grow the color.
            if self.frame != nil, hugging { return true }
        }
        if own.padding != nil, self.padding != nil {
            let insideBackground = self.backgroundColor != nil
            let insideFrame = self.frame?.countsPadding == true
            if (self.paddingInsideBackground ?? false) != insideBackground || (self.paddingInsideFrame ?? false) != insideFrame {
                return true
            }
        }
        if own.cornerRadius != nil, self.cornerRadius != nil || self.backgroundColor != nil { return true }
        if own.borderColor != nil, self.borderColor != nil || (self.backgroundColor != nil && self.padding != nil) { return true }
        if own.shadowColor != nil, self.shadowColor != nil { return true }
        // A coordinate space around padding begins at the padding.
        if own.padding != nil, self.positionSources != nil { return true }
        // What is outside of a moved, turned or scaled view stays where it is, and as it is.
        let isTransformed = own.rotationDegrees != nil || own.scaleX != nil || own.scaleY != nil
            || own.rotationX != nil || own.rotationY != nil
        if isTransformed || own.offsetX != nil || own.offsetY != nil || own.shiftX != nil || own.shiftY != nil {
            if self.frame != nil || self.backgroundColor != nil || self.borderColor != nil { return true }
        }
        // One widget scales, then turns, both around one point.
        let scales = self.scaleX != nil || self.scaleY != nil
        if own.rotationDegrees != nil, self.rotationDegrees != nil || scales { return true }
        if own.scaleX != nil || own.scaleY != nil, scales || (self.rotationDegrees != nil && self.transformAnchor != own.transformAnchor) { return true }
        // What is outside of an outline isn't clipped to it.
        if own.clipShapeKind == "custom" {
            if self.frame != nil || self.padding != nil || self.backgroundColor != nil || self.borderColor != nil { return true }
            if self.shadowColor != nil || self.cornerRadius != nil || self.clipShapeKind != nil { return true }
        }
        if own.colorEffects != nil, self.backgroundColor != nil || self.borderColor != nil || self.shadowColor != nil { return true }
        // What is outside the clipping keeps its room and its color.
        if own.isClipped == true, self.frame != nil || self.padding != nil || self.backgroundColor != nil { return true }
        return false
    }

    /// The part a box draws or is laid out by, and the rest, which is for the widget inside it.
    func splitForBox() -> (box: Self, rest: Self) {
        var box = Self()
        var rest = self
        func move<T>(_ property: WritableKeyPath<Values, T?>) {
            let value = self[dynamicMember: property]
            guard value != nil else { return }
            box[dynamicMember: property] = value
            rest[dynamicMember: property] = nil
        }
        move(\.padding)
        move(\.paddingInsideBackground)
        move(\.paddingInsideFrame)
        move(\.toolbarPlacement)
        move(\.frame)
        move(\.backgroundColor)
        move(\.borderColor)
        move(\.borderWidth)
        move(\.shadowColor)
        move(\.shadowRadius)
        move(\.shadowX)
        move(\.shadowY)
        move(\.cornerRadius)
        move(\.opacity)
        move(\.rotationDegrees)
        move(\.rotationX)
        move(\.blendMode)
        move(\.rotationY)
        move(\.scaleX)
        move(\.scaleY)
        move(\.transformAnchor)
        move(\.clipShapeKind)
        move(\.presentationDetents)
        move(\.presentationSizing)
        move(\.hidesFocusEffect)
        move(\.listRowInsets)
        move(\.positionSources)
        move(\.listRowBackground)
        move(\.listRowIndex)
        move(\.listRowIsSelected)
        move(\.hidesSeparatorAbove)
        move(\.hidesSeparatorBelow)
        move(\.separatorTintAbove)
        move(\.separatorTintBelow)
        move(\.isClipped)
        move(\.zIndex)
        move(\.offsetX)
        move(\.shiftX)
        move(\.shiftY)
        move(\.offsetY)
        move(\.blurRadius)
        move(\.colorEffects)
        move(\.gridCellColumns)
        move(\.gridColumnAlignment)
        move(\.gridCellAnchor)
        move(\.gridCellUnsizedAxes)
        move(\.glassEffect)
        move(\.layoutPriority)
        move(\.fixedSizeHorizontal)
        move(\.fixedSizeVertical)
        move(\.ignoresSafeArea)
        move(\.ignoresTopSafeArea)
        move(\.hidesWindowToolbar)
        move(\.removesSidebarToggle)
        move(\.transitionName)
        move(\.transitionTiming)
        move(\.matchedGeometryID)
        move(\.sidebarWidth)
        move(\.helpText)
        move(\.pointerStyle)
        move(\.dragPayload)
        move(\.movableRow)
        box.animationName = self.animationName
        return (box, rest)
    }
}

// MARK: - Custom control styles

/// TepUI's own styles, which backends draw natively; any other style's `makeBody` is used.
protocol _BuiltinControlStyle {}
extension PlainButtonStyle: _BuiltinControlStyle {}
extension BorderlessButtonStyle: _BuiltinControlStyle {}
extension BorderedButtonStyle: _BuiltinControlStyle {}
extension BorderedProminentButtonStyle: _BuiltinControlStyle {}
extension DefaultButtonStyle: _BuiltinControlStyle {}
extension DefaultToggleStyle: _BuiltinControlStyle {}
extension SwitchToggleStyle: _BuiltinControlStyle {}
extension CheckboxToggleStyle: _BuiltinControlStyle {}
extension ButtonToggleStyle: _BuiltinControlStyle {}

/// What a control does with an app's style. The closure is made anew each time and can't be compared,
/// so the style it was made from is.
protocol _StyleInput: _ComparedInput {
    var style: Any { get }
}

extension _StyleInput {
    @MainActor func isSameInput(as other: Self) -> Bool { SameInputs.areSame(anything: style, other.style) }
}

struct _CustomButtonStyle: _StyleInput {
    nonisolated(unsafe) let style: Any
    let body: @MainActor (ButtonStyleConfiguration) -> AnyView

    @MainActor init<S: ButtonStyle>(_ style: S) {
        self.style = style
        body = { configuration in
            AnyView(_StyleBody(style: style) { $0.makeBody(configuration: configuration) })
        }
    }
}

struct _CustomToggleStyle: _StyleInput {
    nonisolated(unsafe) let style: Any
    let body: @MainActor (ToggleStyleConfiguration) -> AnyView

    nonisolated init<S: ToggleStyle>(_ style: S) {
        nonisolated(unsafe) let style = style
        self.style = style
        body = { configuration in
            AnyView(_StyleBody(style: style) { $0.makeBody(configuration: configuration) })
        }
    }
}

/// Runs a style's `makeBody` with its `@Environment` and `@State` properties in place.
struct _StyleBody<Style, Content: View>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    nonisolated(unsafe) let style: Style
    let makeBody: @MainActor (Style) -> Content

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        reconciler.installDynamicProperties(of: style, into: node, environment: environment)
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: reconciler.tracked(node) { makeBody(style) },
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public extension EnvironmentValues {
    /// The size that `.controlSize(_:)` set for the controls in this view.
    var controlSize: ControlSize {
        get { inheritedStyles.controlSize ?? .regular }
        set { inheritedStyles.controlSize = newValue }
    }
}
