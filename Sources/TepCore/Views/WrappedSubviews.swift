import Foundation

// `Buttons().padding()`, where `Buttons` is several views, pads each of them. A layout that asks for its subviews
// gets as many as without the modifier. Which modifiers do so is measured on macOS: nearly all, but not
// `onGeometryChange` and `searchable`, nor an app's own modifier that puts its content in a container.

/// A modifier's view that a layout looks through, and which it then puts around each of the views inside.
@MainActor
protocol _SeveralWrapping: _SubviewContainerExtractable {
    associatedtype Content: View
    associatedtype Wrapped: View
    var content: Content { get }
    func around(_ subview: Subview) -> Wrapped
    /// Whether a `Spacer` in it still takes the room that is left.
    var keepsSpacers: Bool { get }
    /// What shows something for all of them is at the first.
    static var isAtFirstOnly: Bool { get }
}

extension _SeveralWrapping {
    static var _isSeveral: Bool { _SubviewOwner.isSeveral(Content.self) }
    var _holdsSeveral: Bool { _SubviewOwner.holdsSeveral(content) }
    var keepsSpacers: Bool { true }
    static var isAtFirstOnly: Bool { false }

    func _extractSubviews(into result: inout [Subview], nextID: inout _PlaceCounter, inheritedValues: ContainerValues) {
        var inside: [Subview] = []
        _collectSubviews(from: content, into: &inside, nextID: &nextID, inheritedValues: inheritedValues)
        for (index, subview) in inside.enumerated() {
            result.append(Self.isAtFirstOnly && index > 0 ? subview : Subview(
                id: subview.id, view: around(subview), containerValues: subview.containerValues, isSpacer: subview.isSpacer && keepsSpacers
            ))
        }
    }
}

/// A modifier that does something once, however many views it is around. The view that asked keeps it, as the first
/// of the views can be another one the next time, and `task` would start again.
@MainActor
protocol _OnceForSeveral: _SubviewContainerExtractable {
    associatedtype Content: View
    associatedtype Alone: View
    var content: Content { get }
    /// The same around nothing.
    var alone: Alone { get }
}

extension _OnceForSeveral {
    static var _isSeveral: Bool { _SubviewOwner.isSeveral(Content.self) }
    var _holdsSeveral: Bool { _SubviewOwner.current != nil && _SubviewOwner.holdsSeveral(content) }

    func _extractSubviews(into result: inout [Subview], nextID: inout _PlaceCounter, inheritedValues: ContainerValues) {
        var inner = nextID.inner(.slot(0))
        _SubviewOwner.current?.keep(alone, at: inner)
        _collectSubviews(from: content, into: &result, nextID: &inner, inheritedValues: inheritedValues)
    }
}

// MARK: - Around each

extension ModifierView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { ModifierView<Subview>(content: subview, transform: transform) }
    var keepsSpacers: Bool {
        var own = ModifierContext()
        transform(&own)
        return own.frame == nil && own.padding == nil && own.backgroundColor == nil
    }
}

extension EnvironmentModifierView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { EnvironmentModifierView<Subview>(content: subview, transform: transform) }

    func _extractSubviews(into result: inout [Subview], nextID: inout _PlaceCounter, inheritedValues: ContainerValues) {
        var inside: [Subview] = []
        // The bodies that are looked through read it too.
        _SubviewOwner.with(transform) {
            _collectSubviews(from: content, into: &inside, nextID: &nextID, inheritedValues: inheritedValues)
        }
        result += inside.map { Subview(id: $0.id, view: around($0), containerValues: $0.containerValues, isSpacer: $0.isSpacer) }
    }
}

extension ValueAnimationModifierView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { ValueAnimationModifierView<Subview, Value>(content: subview, animation: animation, value: value) }
}

extension _TransactionView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { _TransactionView<Subview>(content: subview, transform: transform, value: value) }
}

extension _TransitionView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { _TransitionView<Subview>(content: subview, transition: transition) }
}

extension ExplicitIDView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { ExplicitIDView<Subview, ID>(content: subview, explicitID: explicitID) }
}

extension TaggedView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { TaggedView<Subview, TagValue>(content: subview, tagValue: tagValue) }
}

extension BackgroundModifierView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View {
        BackgroundModifierView<Subview, BackgroundContent>(content: subview, alignment: alignment, backgroundContent: backgroundContent)
    }
    var keepsSpacers: Bool { false }
}

extension OverlayModifierView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View {
        OverlayModifierView<Subview, OverlayContent>(content: subview, alignment: alignment, overlayContent: overlayContent)
    }
    var keepsSpacers: Bool { false }
}

extension _StyledBackground: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { _StyledBackground<Subview, S, Style>(content: subview, shape: shape, style: style, fillStyle: fillStyle) }
    var keepsSpacers: Bool { false }
}

extension _ClipShapeView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { _ClipShapeView<Subview, S>(content: subview, shape: shape) }
}

extension CoordinateSpaceView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { CoordinateSpaceView<Subview>(content: subview, name: name) }
}

extension _ContainerRelativeFrameView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { _ContainerRelativeFrameView<Subview>(content: subview, axes: axes, alignment: alignment, sizer: sizer) }
    var keepsSpacers: Bool { false }
}

extension TapGestureModifierView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View {
        TapGestureModifierView<Subview>(content: subview, count: count, coordinateSpace: coordinateSpace, action: action)
    }
}

extension LongPressGestureModifierView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View {
        LongPressGestureModifierView<Subview>(content: subview, minimumDuration: minimumDuration, pressing: pressing, action: action)
    }
}

extension HoverModifierView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { HoverModifierView<Subview>(content: subview, coordinateSpace: coordinateSpace, action: action) }
}

extension GestureModifierView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { GestureModifierView<Subview, G>(content: subview, gesture: gesture, mask: mask, goesFirst: goesFirst) }
}

extension KeyPressModifierView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View {
        KeyPressModifierView<Subview>(content: subview, action: action, isEditCommand: isEditCommand, phases: phases)
    }
}

extension DropDestinationModifierView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { DropDestinationModifierView<Subview>(content: subview, isEnabled: isEnabled, actions: actions) }
}

extension ContextMenuPresentationView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View {
        ContextMenuPresentationView<Subview, MenuItems>(content: subview, menuItems: menuItems, primaryAction: primaryAction)
    }
}

// MARK: - At the first

extension SheetPresentationView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View {
        SheetPresentationView<Subview, SheetContent>(content: subview, isPresented: isPresented, onDismiss: onDismiss, sheetContent: sheetContent)
    }
    static var isAtFirstOnly: Bool { true }
}

extension SheetItemPresentationView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View {
        SheetItemPresentationView<Subview, Item, SheetContent>(content: subview, item: item, onDismiss: onDismiss, sheetContent: sheetContent)
    }
    static var isAtFirstOnly: Bool { true }
}

extension PopoverPresentationView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View {
        PopoverPresentationView<Subview, PopoverContent>(
            content: subview, isPresented: isPresented, isSuggestions: isSuggestions, popoverContent: popoverContent
        )
    }
    static var isAtFirstOnly: Bool { true }
}

extension PopoverItemPresentationView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View {
        PopoverItemPresentationView<Subview, Item, PopoverContent>(content: subview, item: item, popoverContent: popoverContent)
    }
    static var isAtFirstOnly: Bool { true }
}

extension AlertPresentationView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View {
        AlertPresentationView<Subview, Actions, Message>(
            content: subview, title: title, messageText: messageText, isPresented: isPresented, actions: actions, message: message
        )
    }
    static var isAtFirstOnly: Bool { true }
}

extension ConfirmationDialogPresentationView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View {
        ConfirmationDialogPresentationView<Subview, Actions, Message>(
            content: subview, title: title, titleVisibility: titleVisibility, isPresented: isPresented, actions: actions, message: message
        )
    }
    static var isAtFirstOnly: Bool { true }
}

extension ToolbarModifierView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { ToolbarModifierView<Subview, ToolbarContent>(content: subview, toolbarContent: toolbarContent) }
    static var isAtFirstOnly: Bool { true }
}

extension PreferenceValueModifierView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { PreferenceValueModifierView<Subview, Key>(content: subview, value: value) }
    static var isAtFirstOnly: Bool { true }
}

extension AnyView: _SubviewContainerExtractable {
    static var _isSeveral: Bool { false }
}

// MARK: - Once

extension OnAppearView: _OnceForSeveral {
    var alone: some View { OnAppearView<EmptyView>(content: EmptyView(), action: action) }
}

extension OnDisappearView: _OnceForSeveral {
    var alone: some View { OnDisappearView<EmptyView>(content: EmptyView(), action: action) }
}

extension OnOpenURLView: _OnceForSeveral {
    var alone: some View { OnOpenURLView<EmptyView>(content: EmptyView(), action: action) }
}

extension OnChangeView: _OnceForSeveral {
    var alone: some View { OnChangeView<EmptyView, Value>(content: EmptyView(), value: value, initial: initial, action: action) }
}

extension TaskModifierView: _OnceForSeveral {
    var alone: some View { TaskModifierView<EmptyView, ID>(content: EmptyView(), taskID: taskID, priority: priority, action: action) }
}

// MARK: - An app's own modifiers

extension _ViewModifier_Content: _SubviewContainerExtractable {
    // Whether it is depends on what the modifier is around, which `ModifiedContent` knows.
    static var _isSeveral: Bool { true }
    var _holdsSeveral: Bool { wrapped.map { _SubviewOwner.holdsSeveral($0) } ?? false }

    func _extractSubviews(into result: inout [Subview], nextID: inout _PlaceCounter, inheritedValues: ContainerValues) {
        guard let wrapped else { return }
        _collectSubviews(from: wrapped, into: &result, nextID: &nextID, inheritedValues: inheritedValues)
    }
}

extension ModifiedContent: _SubviewContainerExtractable {
    static var _isSeveral: Bool { _SubviewOwner.isSeveral(Content.self) && _SubviewOwner.isSeveral(Modifier.Body.self) }
    var _holdsSeveral: Bool {
        _SubviewOwner.current != nil && _SubviewOwner.isSeveral(Modifier.Body.self) && _SubviewOwner.holdsSeveral(content)
    }

    func _extractSubviews(into result: inout [Subview], nextID: inout _PlaceCounter, inheritedValues: ContainerValues) {
        guard let owner = _SubviewOwner.current else { return }
        var inner = nextID.inner(.slot(0))
        _collectSubviews(from: owner.body(of: modifier, around: content, at: inner), into: &result, nextID: &inner, inheritedValues: inheritedValues)
    }
}
