// Core SwiftUI-compatible leaf and interactive primitive views.

// MARK: - Text

// Conforms to View in an extension, as in SwiftUI, so that apps can extend it outside the main actor.
public struct Text: Sendable {
    public enum DateStyle: String, Codable, Hashable, Sendable {
        case time
        case date
        case relative
        case offset
        case timer
    }

    nonisolated public let content: String
    /// What it shows, if not just `content`.
    indirect enum Source: Sendable {
        case localized(LocalizedText)
        case pieces([TextPiece])
        case joined([Text])
    }
    var source: Source?
    var style = TextStyle()
    var accessibility = TextAccessibility()

    nonisolated init(_ localized: LocalizedText) {
        content = localized.pieces().map(\.text).joined()
        source = .localized(localized)
    }

    nonisolated init(_ pieces: [TextPiece]) {
        content = pieces.map(\.text).joined()
        source = .pieces(pieces)
    }

    nonisolated init(_ parts: [Text]) {
        content = parts.map(\.content).joined()
        source = .joined(parts)
    }

    /// Its parts with their own styles, without `style`. They are looked up again for `locale`, if given.
    nonisolated func pieces(for locale: Locale? = nil, at now: Date = Date()) -> [TextPiece] {
        switch source {
        case nil: [TextPiece(text: content)]
        case .localized(let text): text.pieces(for: locale).map { $0.at(now, locale) }
        case .pieces(let pieces): pieces.map { $0.at(now, locale) }
        case .joined(let parts):
            TextPiece.merged(parts.flatMap { part in
                part.pieces(for: locale, at: now).map { $0.filled(from: part.style) }
            })
        }
    }

    nonisolated var styledPieces: [TextPiece] {
        pieces().map { $0.filled(from: style) }
    }

    @_disfavoredOverload
    nonisolated public init(_ content: String) {
        self.content = content
    }

    nonisolated public init(verbatim content: String) {
        self.content = content
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ content: S) {
        self.content = String(content)
    }

    nonisolated public init<F: FormatStyle>(_ input: F.FormatInput, format: F) where F.FormatOutput == String {
        self.content = format.format(input)
    }

    nonisolated public init<Subject>(_ subject: Subject, formatter: Formatter) {
        self.content = formatter.string(for: subject) ?? String(describing: subject)
    }

    nonisolated public init(_ image: Image) {
        if let picture = TextPicture(image) {
            self.content = "•"
            var piece = TextPiece(text: "•")
            piece.style.image = image.source
            piece.style.imageSize = picture.size
            piece.style.picture = picture
            self.source = .pieces([piece])
            return
        }
        switch image.source {
        case .systemSymbol(""), .named(""), .filePath(""), .url, .data:
            self.content = ""
        case .systemSymbol, .named, .filePath:
            // For who doesn't draw it.
            self.content = "•"
            var piece = TextPiece(text: "•")
            piece.style.image = image.source
            piece.style.imageSize = image.assetSize
            piece.style.darkImage = image.asset?.dark.map { .filePath($0.path) }
            self.source = .pieces([piece])
        }
    }
}

extension Text: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        var style = style
        let now = Date()
        var pieces = pieces(for: environment.locale == Localization.locale ? nil : environment.locale, at: now)
        pieces.apply(modifiers.textCase ?? environment.inheritedStyles.textCase ?? nil)
        if let transition = environment.textTransition, environment.textRenderer == nil {
            return _reconcile(
                changingBy: transition, pieces, into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
        }
        TextPiece.resolvePictures(in: &pieces, for: node, environment)
        node.refresh(at: pieces.lazy.compactMap { $0.clock?.nextChange(now, environment.locale) }.min())
        if pieces.count == 1 {
            // One style is that of the whole widget.
            style = pieces[0].style.filled(from: style)
            pieces[0].style = TextStyle()
        }
        props.text = pieces.count == 1 ? pieces[0].text : pieces.map(\.text).joined()
        var modifiers = modifiers
        style.apply(to: &modifiers, environment: environment)
        if modifiers.accessibilityLabel == nil { modifiers.accessibilityLabel = spokenLabel }
        if let level = accessibility.heading {
            modifiers.accessibilityTraits = (modifiers.accessibilityTraits ?? []).union(.isHeader)
            modifiers.headingLevel = level == .unspecified ? nil : Int(level.rawValue)
        }
        modifiers.applying(to: &props, environment: environment)

        // Widgets have no property for these.
        var drawn = TextStyle()
        drawn.isUnderlined = style.isUnderlined ?? modifiers.isUnderlined ?? environment.inheritedStyles.isUnderlined
        drawn.isStruckThrough = style.isStruckThrough ?? modifiers.isStruckThrough ?? environment.inheritedStyles.isStruckThrough
        drawn.backgroundColor = style.backgroundColor
        drawn.baselineOffset = style.baselineOffset ?? modifiers.baselineOffset ?? environment.inheritedStyles.baselineOffset
        drawn.link = style.link
        if let renderer = environment.textRenderer, style.image == nil {
            let pieces = pieces.map { TextPiece(text: $0.text, style: $0.style.filled(from: style)) }
            return reconcile(drawnBy: renderer, pieces, props, into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
        }
        if pieces.count > 1 || drawn.needsRun || style.image != nil {
            props.textRuns = pieces.map { piece in
                var own = piece.style.filled(from: drawn)
                if own.isSecondaryScale ?? style.isSecondaryScale == true {
                    // The widget's font has the size already if all of the text is secondary.
                    own.font = own.font?.secondaryScale ?? (style.isSecondaryScale == true ? nil : (props.font ?? .body).secondaryScale)
                }
                if environment.colorScheme == .dark { own.image = own.darkImage ?? own.image }
                return TextRun(TextPiece(text: piece.text, style: own))
            }
            if let image = environment.colorScheme == .dark ? style.darkImage ?? style.image : style.image {
                props.textRuns?[0].image = image
                props.textRuns?[0].imageSize = style.imageSize
            }
        }
        var linkPressed: (@MainActor (String) -> Void)?
        if props.textRuns?.contains(where: { $0.link != nil }) == true {
            linkPressed = { link in
                if let url = URL(string: link) { environment.openURL(url) }
            }
        }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .text, properties: props),
            textChanged: linkPressed
        )
    }
}

// MARK: - Button

public enum ButtonRole: String, Equatable, Hashable, Sendable {
    case destructive
    case cancel
    case close
    case confirm
}

public struct Button<LabelView: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String?
    public let systemImage: String?
    public let role: ButtonRole?
    public let action: @MainActor () -> Void
    nonisolated(unsafe) let customLabel: LabelView?

    nonisolated public init(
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

    @_disfavoredOverload
    nonisolated public init(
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

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        systemImage: String,
        role: ButtonRole? = nil,
        action: @escaping @MainActor () -> Void
    ) where LabelView == TepCore.Label<Text, Image> {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.action = action
        self.customLabel = nil
    }

    /// Role-inferred label button (SwiftUI iOS 26+): e.g. `Button(role: .close) { ... }` or `Button(role: .confirm) { ... }`.
    nonisolated public init(
        role: ButtonRole,
        action: @escaping @MainActor () -> Void
    ) where LabelView == EmptyView {
        switch role {
        case .close:
            self.title = "Close"
            self.systemImage = "xmark"
        case .confirm:
            self.title = "Confirm"
            self.systemImage = "checkmark"
        case .cancel:
            self.title = "Cancel"
            self.systemImage = nil
        case .destructive:
            self.title = "Delete"
            self.systemImage = "trash"
        }
        self.role = role
        self.action = action
        self.customLabel = nil
    }

    /// Swift 6 `.defaultIsolation(MainActor.self)` compatibility: allows passing non-`@Sendable`
    /// stored `() -> Void` closures directly into `Button(action:)` from `@MainActor` views.
    @_disfavoredOverload
    @MainActor public init(
        role: ButtonRole? = nil,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> LabelView
    ) {
        nonisolated(unsafe) let callback = action
        self.title = nil
        self.systemImage = nil
        self.role = role
        self.action = { callback() }
        self.customLabel = label()
    }

    @_disfavoredOverload
    @MainActor public init(
        _ title: String,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) where LabelView == Text {
        nonisolated(unsafe) let callback = action
        self.title = title
        self.systemImage = nil
        self.role = role
        self.action = { callback() }
        self.customLabel = nil
    }

    @_disfavoredOverload
    @MainActor public init(
        _ title: String,
        systemImage: String,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) where LabelView == TepCore.Label<Text, Image> {
        nonisolated(unsafe) let callback = action
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.action = { callback() }
        self.customLabel = nil
    }

    nonisolated init(
        title: String?, systemImage: String?, role: ButtonRole?, action: @escaping @MainActor () -> Void, customLabel: LabelView?
    ) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.action = action
        self.customLabel = customLabel
    }

    private var labelForStyle: AnyView {
        if let customLabel {
            AnyView(customLabel)
        } else if let systemImage {
            AnyView(Label(title ?? "", systemImage: systemImage))
        } else {
            AnyView(Text(title ?? ""))
        }
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if let style = environment.inheritedStyles.customPrimitiveButtonStyle {
            // The style makes the button, usually from this one.
            var styleEnvironment = environment
            styleEnvironment.inheritedStyles.customPrimitiveButtonStyle = nil
            styleEnvironment.inheritedStyles.buttonStyleName = nil
            style.body(PrimitiveButtonStyleConfiguration(
                role: role, label: .init(content: labelForStyle), title: title, systemImage: systemImage,
                action: action, afterAction: environment.autoDismissOnButtonAction
            ))._reconcile(into: node, reconciler: reconciler, environment: styleEnvironment, modifiers: modifiers)
            return
        }
        var modifiers = modifiers
        if environment.buttonSizing == .flexible, modifiers.frame == nil {
            modifiers.frame = FrameConstraints(maxWidth: .infinity, alignment: .center)
        }
        var props = WidgetProperties()
        props.title = title
        props.systemImage = systemImage
        props.buttonRole = role?.rawValue
        modifiers.applying(to: &props, environment: environment)
        var customLabel = customLabel
        if let title, let systemImage, let style = environment.labelStyle(title: title, symbol: systemImage) {
            switch style.parts {
            case .both: break
            case .title: props.systemImage = nil
            case .icon:
                props.title = nil
                props.accessibilityLabel = props.accessibilityLabel ?? title
            case nil:
                customLabel = Label(title, systemImage: systemImage) as? LabelView
                if customLabel != nil {
                    props.title = nil
                    props.systemImage = nil
                }
            }
        }
        let isDisabled = props.isDisabled ?? false
        let actionClosure = action
        let autoDismiss = environment.autoDismissOnButtonAction
        let chosen = autoDismiss == nil ? nil : environment.dialogOptions.chosen, role = role
        let combinedAction: (@MainActor () -> Void)? = if isDisabled {
            nil
        } else {
            { @MainActor in
                actionClosure()
                autoDismiss?()
                chosen?(role)
            }
        }
        let styled = environment.inheritedStyles.customButtonStyle.map { style in
            style.body(ButtonStyleConfiguration(role: role, label: .init(content: labelForStyle), isPressed: node.isPressed && !isDisabled))
        }
        var pressChanged: (@MainActor (Bool) -> Void)?
        if styled != nil {
            props.tracksPresses = true
            pressChanged = { [weak node] isPressed in
                guard let node, node.isPressed != isPressed else { return }
                node.isPressed = isPressed
                node.markDirty()
            }
            // The style draws the button; the native one only takes the clicks, keys and focus.
            props.accessibilityLabel = props.accessibilityLabel ?? title
            props.title = nil
            props.systemImage = nil
            props.buttonStyleName = "plain"
        }
        var clicked = combinedAction
        if environment.buttonRepeatBehavior == .enabled {
            let repeating = node.stateBackings[108] as? _ButtonRepeating ?? _ButtonRepeating()
            node.stateBackings[108] = repeating
            repeating.action = combinedAction
            if combinedAction != nil { clicked = { repeating.click() } }
            props.tracksPresses = true
            let own = pressChanged
            pressChanged = { isPressed in
                own?(isPressed)
                repeating.pressChanged(isPressed)
            }
        }
        var heldOver: (@MainActor (Bool) -> Void)?, dropped: (@MainActor ([String]) -> Bool)?
        if environment.springLoadingBehavior == .enabled, clicked != nil {
            let spring = node.stateBackings[112] as? _SpringLoading ?? _SpringLoading()
            node.stateBackings[112] = spring
            spring.action = clicked
            props.acceptsDrop = true
            heldOver = { isOver in spring.hover(isOver) }
            dropped = { _ in
                _DragCenter.current?.operation = .cancel
                return false
            }
        }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .button, properties: props),
            action: clicked,
            boolChanged: pressChanged,
            hoverChanged: heldOver,
            dropReceived: dropped
        )
        if let styled {
            var labelEnvironment = environment
            labelEnvironment.inheritedStyles.customButtonStyle = nil
            labelEnvironment.inheritedStyles.buttonStyleName = nil
            let styledID = node.identity.appending(.slot(1))
            let styledNode = reconciler.reconcile(
                view: styled, existing: node.childrenByIdentity[styledID], identity: styledID,
                environment: labelEnvironment, modifiers: ModifierContext(), parent: node
            )
            reconciler.attachChildren([styledNode], to: node)
            return
        }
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

public struct Toggle<LabelView: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    private let isOn: Binding<Bool>
    nonisolated(unsafe) private let customLabel: LabelView?

    @_disfavoredOverload
    nonisolated public init(_ title: String, isOn: Binding<Bool>) where LabelView == Text {
        self.title = title
        self.isOn = isOn
        self.customLabel = nil
    }

    nonisolated public init(isOn: Binding<Bool>, @ViewBuilder label: () -> LabelView) {
        self.title = ""
        self.isOn = isOn
        self.customLabel = label()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if let style = environment.inheritedStyles.customToggleStyle {
            let label: AnyView = if let customLabel { AnyView(customLabel) } else { AnyView(Text(title)) }
            var bodyEnvironment = environment
            bodyEnvironment.inheritedStyles.customToggleStyle = nil
            bodyEnvironment.inheritedStyles.toggleStyleName = nil
            var bodyModifiers = modifiers
            bodyModifiers.toggleStyleName = nil
            reconciler.releaseWidget(of: node)
            let styledID = node.identity.appending(.slot(1))
            let styledNode = reconciler.reconcile(
                view: style.body(ToggleStyleConfiguration(label: .init(content: label), isOn: isOn)),
                existing: node.childrenByIdentity[styledID], identity: styledID,
                environment: bodyEnvironment, modifiers: bodyModifiers, parent: node
            )
            reconciler.replaceChildren(of: node, with: [styledNode])
            return
        }
        var props = WidgetProperties()
        let hidesLabel = modifiers.labelsHidden ?? environment.inheritedStyles.labelsHidden == true
        props.title = hidesLabel && customLabel != nil ? _labelText(of: customLabel) : title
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

/// The words of a label that isn't shown.
func _labelText(of label: (some View)?) -> String {
    (label as? any _LabelDescriptorProvider)?._extractLabel().title ?? ""
}

// MARK: - TextField

public struct TextField<Label: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public internal(set) var placeholder: String
    /// The title, if a prompt is shown in its place.
    var promptTitle: String?
    public let isMultiline: Bool
    private let text: Binding<String>
    var selection: Binding<TextSelection?>?
    var onEditingChanged: (@MainActor (Bool) -> Void)?
    var onCommit: (@MainActor () -> Void)?
    /// Set for the field that a style of the app gets.
    private var secure: SecureField?
    private var outer: _FieldModifiers?

    /// What a style of the app gets for `field`.
    init<Other: View>(styling field: TextField<Other>, secure: SecureField? = nil, outer: _FieldModifiers) where Label == _StyleContent {
        placeholder = field.placeholder
        promptTitle = field.promptTitle
        isMultiline = field.isMultiline
        text = field.text
        selection = field.selection
        onEditingChanged = field.onEditingChanged
        onCommit = field.onCommit
        self.secure = secure
        self.outer = outer
    }

    nonisolated public init(_ placeholder: String, text: Binding<String>) where Label == Text {
        self.placeholder = placeholder
        self.isMultiline = false
        self.text = text
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String, text: Binding<String>, prompt: Text?) where Label == Text {
        self.placeholder = prompt?.content ?? title
        if prompt != nil { self.promptTitle = title }
        self.isMultiline = false
        self.text = text
    }

    nonisolated public init(_ placeholder: String, text: Binding<String>, axis: Axis) where Label == Text {
        self.placeholder = placeholder
        self.isMultiline = (axis == .vertical)
        self.text = text
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String, text: Binding<String>, prompt: Text?, axis: Axis) where Label == Text {
        self.placeholder = prompt?.content ?? title
        if prompt != nil { self.promptTitle = title }
        self.isMultiline = (axis == .vertical)
        self.text = text
    }

    nonisolated public init(
        text: Binding<String>,
        prompt: Text? = nil,
        axis: Axis = .horizontal,
        @ViewBuilder label: () -> Label
    ) {
        let built = label()
        if let prompt {
            self.placeholder = prompt.content
            self.promptTitle = (built as? Text)?.content
        } else if let textLabel = built as? Text {
            self.placeholder = textLabel.content
        } else {
            self.placeholder = ""
        }
        self.isMultiline = (axis == .vertical)
        self.text = text
    }

    @_disfavoredOverload
    public init<F: ParseableFormatStyle>(
        _ title: String,
        value: Binding<F.FormatInput>,
        format: F,
        prompt: Text? = nil
    ) where F.FormatOutput == String, Label == Text {
        self.placeholder = prompt?.content ?? title
        if prompt != nil { self.promptTitle = title }
        self.isMultiline = false
        nonisolated(unsafe) let fmt = format
        self.text = Binding<String>(
            get: { fmt.format(value.wrappedValue) },
            set: { newText in
                if let parsed = try? fmt.parseStrategy.parse(newText) {
                    value.wrappedValue = parsed
                }
            }
        )
    }

    @_disfavoredOverload
    public init<F: ParseableFormatStyle>(
        _ title: String,
        value: Binding<F.FormatInput?>,
        format: F,
        prompt: Text? = nil
    ) where F.FormatOutput == String, Label == Text {
        self.placeholder = prompt?.content ?? title
        if prompt != nil { self.promptTitle = title }
        self.isMultiline = false
        nonisolated(unsafe) let fmt = format
        self.text = Binding<String>(
            get: { value.wrappedValue.map { fmt.format($0) } ?? "" },
            set: { newText in
                if newText.isEmpty {
                    value.wrappedValue = nil
                } else if let parsed = try? fmt.parseStrategy.parse(newText) {
                    value.wrappedValue = parsed
                }
            }
        )
    }

    public init<F: ParseableFormatStyle>(
        _ titleKey: LocalizedStringKey,
        value: Binding<F.FormatInput>,
        format: F,
        prompt: Text? = nil
    ) where F.FormatOutput == String, Label == Text {
        self.init(titleKey.stringValue, value: value, format: format, prompt: prompt)
    }

    public init<F: ParseableFormatStyle>(
        _ titleKey: LocalizedStringKey,
        value: Binding<F.FormatInput?>,
        format: F,
        prompt: Text? = nil
    ) where F.FormatOutput == String, Label == Text {
        self.init(titleKey.stringValue, value: value, format: format, prompt: prompt)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if let secure {
            return secure._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: outer?.added(to: modifiers) ?? modifiers)
        }
        let modifiers = outer?.added(to: modifiers) ?? modifiers
        let split = _FieldModifiers(modifiers)
        if reconciler.showsStyled(
            on: node, environment: environment, modifiers: split.rest,
            configuration: TextField<_StyleContent>(styling: self, outer: split)
        ) { return }
        var props = WidgetProperties()
        props.placeholder = placeholder
        props.text = text.wrappedValue
        if isMultiline {
            props.isMultiline = true
        }
        props.textSelection = _selectionLink(selection, text: text)
        modifiers.applying(to: &props, environment: environment)
        _LabeledFields.limit(&props, of: node, in: environment)
        let binding = text
        let suggesting = environment.textSuggesting
        suggesting?.text = text
        var focusChanged = modifiers.focusChanged
        if let onEditingChanged {
            let own = focusChanged
            focusChanged = { isFocused in
                onEditingChanged(isFocused)
                own?(isFocused)
            }
        }
        if let suggesting {
            suggesting.shown.follow(props, after: node.lastDescriptor)
            let own = focusChanged
            focusChanged = { isFocused in
                if isFocused { suggesting.shown.set(true) } else { suggesting.shown.fieldLostFocus() }
                own?(isFocused)
            }
        }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .textField, properties: props),
            action: environment.submitAction(after: onCommit),
            textChanged: { newValue in
                if newValue != binding.wrappedValue { suggesting?.shown.set(true) }
                binding.wrappedValue = newValue
            },
            focusChanged: focusChanged
        )
    }
}

extension TextField {
    public init<F: ParseableFormatStyle>(
        value: Binding<F.FormatInput>, format: F, prompt: Text? = nil, @ViewBuilder label: () -> Label
    ) where F.FormatOutput == String {
        self.init(text: TextField<Text>("", value: value, format: format).text, prompt: prompt, label: label)
    }

    public init<F: ParseableFormatStyle>(
        value: Binding<F.FormatInput?>, format: F, prompt: Text? = nil, @ViewBuilder label: () -> Label
    ) where F.FormatOutput == String {
        self.init(text: TextField<Text>("", value: value, format: format).text, prompt: prompt, label: label)
    }

    /// Text that the formatter doesn't understand leaves the value as it is. Off Apple platforms
    /// only a `NumberFormatter` or `DateFormatter` can read text; with others the value never changes.
    nonisolated public init<V>(value: Binding<V>, formatter: Formatter, prompt: Text? = nil, @ViewBuilder label: () -> Label) {
        nonisolated(unsafe) let formatter = formatter
        let text = Binding<String>(
            get: { formatter.string(for: value.wrappedValue) ?? "" },
            set: { if let parsed = _parsed($0, by: formatter) as? V { value.wrappedValue = parsed } })
        self.init(text: text, prompt: prompt, label: label)
    }
}

extension TextField where Label == Text {
    nonisolated public init<V>(_ titleKey: LocalizedStringKey, value: Binding<V>, formatter: Formatter, prompt: Text? = nil) {
        self.init(value: value, formatter: formatter, prompt: prompt) { Text(titleKey) }
    }

    @_disfavoredOverload
    nonisolated public init<V>(_ title: String, value: Binding<V>, formatter: Formatter, prompt: Text? = nil) {
        self.init(value: value, formatter: formatter, prompt: prompt) { Text(verbatim: title) }
    }
}

/// What `formatter` makes of `text`, or nil if it doesn't understand it.
private func _parsed(_ text: String, by formatter: Formatter) -> Any? {
    #if canImport(Darwin)
    var object: AnyObject?
    return formatter.getObjectValue(&object, for: text, errorDescription: nil) ? object : nil
    #else
    // Foundation can't ask just any formatter off Apple platforms.
    switch formatter {
    case let formatter as NumberFormatter: return formatter.number(from: text)
    case let formatter as DateFormatter: return formatter.date(from: text)
    default: return nil
    }
    #endif
}

// MARK: - Label

public struct Label<Title: View, Icon: View>: View {
    public let title: String
    public let systemImage: String
    nonisolated(unsafe) private let titleView: Title
    nonisolated(unsafe) private let iconView: Icon

    @_disfavoredOverload
    nonisolated public init(_ title: String, systemImage: String) where Title == Text, Icon == Image {
        self.title = title
        self.systemImage = systemImage
        self.titleView = Text(title)
        self.iconView = Image(systemName: systemImage)
    }

    nonisolated public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) {
        self.title = ""
        self.systemImage = ""
        self.titleView = title()
        self.iconView = icon()
    }

    public var body: some View {
        LabelLayout(name: title, symbol: systemImage, title: titleView, icon: iconView)
    }
}

/// A label's icon and title: in a row, or stacked in a ContentUnavailableView's label.
private struct LabelLayout<Title: View, Icon: View>: View {
    let name: String
    let symbol: String
    let title: Title
    let icon: Icon
    @Environment(\._barLabels) private var barLabels
    @Environment(\.stacksLabels) private var stacksLabels
    @Environment(\.inheritedStyles.labelStyle) private var ownStyle
    @Environment(\.labelIconToTitleSpacing) private var spacing
    @Environment(\.labelReservedIconWidth) private var iconWidth
    @Environment(\.listItemTint) private var tint

    init(name: String, symbol: String, title: Title, icon: Icon) {
        self.name = name
        self.symbol = symbol
        self.title = title
        self.icon = icon
    }

    private var style: _LabelStyleBox? {
        var environment = EnvironmentValues()
        (environment._barLabels, environment.inheritedStyles.labelStyle) = (barLabels, ownStyle)
        return environment.labelStyle(title: name, symbol: symbol)
    }

    var body: some View {
        if stacksLabels {
            VStack(spacing: 12) {
                icon
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary)
                title
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
            }
        } else if let style, style.parts != .both {
            let styled = style.body(LabelStyleConfiguration(title: .init(content: AnyView(title)), icon: .init(content: AnyView(icon))))
            if style.parts == .icon, !name.isEmpty {
                styled.accessibilityLabel(name)
            } else {
                styled
            }
        } else {
            HStack(spacing: spacing.map { Double($0) } ?? 6) {
                if let tint {
                    icon.foregroundStyle(tint.color).frame(minWidth: iconWidth)
                } else if let iconWidth {
                    icon.frame(minWidth: iconWidth)
                } else {
                    icon
                }
                title
            }
        }
    }
}

// MARK: - ProgressView, Divider, Spacer, Color

public struct ProgressView: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public private(set) var title: String?
    public let value: Double?
    public let total: Double?
    private var customLabel: AnyView?
    private var currentValueLabel: AnyView?
    /// Where the value comes from, if from the time.
    var timer: ProgressTimer?

    nonisolated public init<L: View, C: View>(
        value: Double?, total: Double = 1.0, @ViewBuilder label: () -> L, @ViewBuilder currentValueLabel: () -> C
    ) {
        self.init(value: value, total: total, label: label)
        self.currentValueLabel = AnyView(currentValueLabel())
    }

    nonisolated public init(_ configuration: ProgressViewStyleConfiguration) {
        title = nil
        value = configuration.fractionCompleted
        total = configuration.fractionCompleted == nil ? nil : 1
        customLabel = configuration.label?.view
        currentValueLabel = configuration.currentValueLabel?.view
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String? = nil) {
        self.title = title
        self.value = nil
        self.total = nil
        self.customLabel = nil
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String? = nil, value: Double?, total: Double = 1.0) {
        self.title = title
        self.value = value
        self.total = total
        self.customLabel = nil
    }

    nonisolated public init<L: View>(@ViewBuilder label: () -> L) {
        self.title = nil
        self.value = nil
        self.total = nil
        self.customLabel = AnyView(label())
    }

    nonisolated public init<L: View>(value: Double?, total: Double = 1.0, @ViewBuilder label: () -> L) {
        self.title = nil
        self.value = value
        self.total = total
        self.customLabel = AnyView(label())
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let now = Date(), value = timer?.value(at: now) ?? value
        node.refresh(at: timer?.nextChange(after: now))
        let label = customLabel.map { _StyleContent($0) } ?? title.map { _StyleContent(Text(verbatim: $0)) }
        let fraction = value.map { min(max($0 / (total ?? 1), 0), 1) }
        if reconciler.showsStyled(on: node, environment: environment, modifiers: modifiers, configuration: ProgressViewStyleConfiguration(
            fractionCompleted: fraction, label: label, currentValueLabel: currentValueLabel.map { _StyleContent($0) }
        )) { return }
        let ownLabel = customLabel ?? (reconciler.backend.showsProgressTitles ? nil : title.flatMap { $0.isEmpty ? nil : AnyView(Text(verbatim: $0)) })
        if ownLabel != nil || currentValueLabel != nil {
            // No host has room for these in its bar or spinner. A label is above a bar, and below a spinner.
            var plain = self
            (plain.title, plain.customLabel, plain.currentValueLabel) = (ownLabel == nil ? title : nil, nil, nil)
            let style = modifiers.progressViewStyleName
            let isBar = style == "linear" || (style != "circular" && value != nil)
            let id = node.identity.appending(.slot(91))
            let child = reconciler.reconcile(
                view: VStack(alignment: isBar ? .leading : .center, spacing: isBar ? 4 : 8) {
                    if isBar, let ownLabel { ownLabel }
                    ModifierView(content: plain) { $0.progressViewStyleName = style }
                    if !isBar, let ownLabel { ownLabel.foregroundColor(.secondary) }
                    if let currentValueLabel { currentValueLabel.font(.caption).foregroundColor(.secondary) }
                },
                existing: node.childrenByIdentity[id], identity: id, environment: environment, modifiers: modifiers, parent: node)
            reconciler.releaseWidget(of: node)
            return reconciler.replaceChildren(of: node, with: [child])
        }
        var props = WidgetProperties()
        props.title = title
        props.doubleValue = value
        if let total {
            props.rangeLower = 0
            props.rangeUpper = total
        }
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

    nonisolated public init() {}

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

    nonisolated public let minLength: Double?

    nonisolated public init(minLength: CGFloat? = nil) {
        self.minLength = minLength.map(Double.init)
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

/// Xcode 15+ generated asset-catalog color reference (`Color(.myColor)`).
public struct ColorResource: Hashable, @unchecked Sendable {
    public let name: String
    public let bundle: Bundle?

    nonisolated public init(name: String, bundle: Bundle? = nil) {
        self.name = name
        self.bundle = bundle
    }

    nonisolated public static func == (lhs: ColorResource, rhs: ColorResource) -> Bool {
        lhs.name == rhs.name && lhs.bundle === rhs.bundle
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(name)
        hasher.combine(bundle.map(ObjectIdentifier.init))
    }
}

/// Xcode 15+ generated asset-catalog image reference (`Image(.myImage)`).
public struct ImageResource: Hashable, @unchecked Sendable {
    public let name: String
    public let bundle: Bundle?

    nonisolated public init(name: String, bundle: Bundle? = nil) {
        self.name = name
        self.bundle = bundle
    }

    nonisolated public static func == (lhs: ImageResource, rhs: ImageResource) -> Bool {
        lhs.name == rhs.name && lhs.bundle === rhs.bundle
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(name)
        hasher.combine(bundle.map(ObjectIdentifier.init))
    }
}

public struct Color: Equatable, Hashable, Sendable {
    public let value: ColorValue

    nonisolated public init(_ value: ColorValue) {
        self.value = value
    }

    nonisolated public init(red: Double, green: Double, blue: Double, opacity: Double = 1.0) {
        self.value = .rgba(red: red, green: green, blue: blue, opacity: opacity)
    }

    nonisolated public init(white: Double, opacity: Double = 1.0) {
        self.value = .rgba(red: white, green: white, blue: white, opacity: opacity)
    }

    public struct Resolved: Equatable, Hashable, Sendable, Codable {
        public var red: Float
        public var green: Float
        public var blue: Float
        public var opacity: Float

        nonisolated public init(red: Float, green: Float, blue: Float, opacity: Float = 1.0) {
            self.red = red
            self.green = green
            self.blue = blue
            self.opacity = opacity
        }
    }

    nonisolated public func resolve(in environment: EnvironmentValues) -> Color.Resolved {
        let value = value.resolved(tint: environment.tintColor, environment.colorScheme)
        let r: Double
        let g: Double
        let b: Double
        switch value.semantic {
        case .primary:
            let v: Double = environment.colorScheme == .dark ? 1.0 : 0.0
            (r, g, b) = (v, v, v)
        case .secondary:
            let v: Double = environment.colorScheme == .dark ? 0.7 : 0.35
            (r, g, b) = (v, v, v)
        case .tertiary:
            let v: Double = environment.colorScheme == .dark ? 0.5 : 0.55
            (r, g, b) = (v, v, v)
        default:
            (r, g, b) = (value.red, value.green, value.blue)
        }
        return Color.Resolved(
            red: Float(r),
            green: Float(g),
            blue: Float(b),
            opacity: Float(value.opacity)
        )
    }

    nonisolated public var gradient: AnyGradient {
        AnyGradient(color: self)
    }

    /// Creates a `Color` from a named color asset (`*.xcassets/<name>.colorset/Contents.json`),
    /// falling back gracefully to `.accentColor` when the catalog entry is not present on disk.
    nonisolated public init(_ name: String, bundle: Bundle? = nil) {
        if let both = TepAssetCatalog.resolveAdaptiveColor(named: name, bundle: bundle) {
            self.value = both.light.inDarkTheme(both.dark)
        } else {
            self.value = ColorValue.accentColor
        }
    }

    /// Creates a `Color` from an Xcode 15+ asset-catalog `ColorResource` symbol (e.g. `Color(.brandAccent)`).
    nonisolated public init(_ resource: ColorResource) {
        self.init(resource.name, bundle: resource.bundle)
    }

    /// Returns a copy of this `Color` with its opacity multiplied by `opacity`.
    /// Declared directly on `Color` so `Color.black.opacity(0.2)` returns `Color`, not `ModifierView<Color>`.
    nonisolated public func opacity(_ opacity: Double) -> Color {
        var next = value
        next.opacity = value.opacity * opacity
        return Color(next)
    }

    public static let primary = Color(.primary)
    public static let secondary = Color(.secondary)
    public static let tertiary = Color(.tertiary)
    public static let accentColor = Color(.accentColor)
    public static let clear = Color(.clear)
    public static let red = Color(.red)
    public static let green = Color(.green)
    public static let blue = Color(.blue)
    public static let orange = Color(.orange)
    public static let yellow = Color(.yellow)
    public static let purple = Color(.purple)
    public static let teal = Color(.teal)
    public static let indigo = Color(.indigo)
    public static let mint = Color(.mint)
    public static let cyan = Color(.cyan)
    public static let pink = Color(.pink)
    public static let brown = Color(.brown)
    public static let gray = Color(.gray)
    public static let white = Color(.white)
    public static let black = Color(.black)
}

extension Color: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var modifiers = modifiers
        if value.opacity == 0 { modifiers.letTouchesThrough() }
        var props = WidgetProperties()
        props.color = value
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .color, properties: props)
        )
    }
}
