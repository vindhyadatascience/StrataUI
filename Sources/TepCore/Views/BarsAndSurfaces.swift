// The looks of bars, sheets, lists and buttons, and what a row allows.

import Foundation

/// Which edits a row of a `ForEach` allows: its content says so, its buttons show it.
@MainActor
final class _RowEditing: ObservableObject {
    @Published var isDeleteDisabled = false
    @Published var isMoveDisabled = false
}

private struct RowEditingKey: EnvironmentKey {
    static var defaultValue: _RowEditing? { nil }
}

extension EnvironmentValues {
    var rowEditing: _RowEditing? {
        get { self[RowEditingKey.self] }
        set { self[RowEditingKey.self] = newValue }
    }
}

private struct RowEditingView<Content: View>: View {
    let content: Content
    let part: ReferenceWritableKeyPath<_RowEditing, Bool>
    let isDisabled: Bool
    @Environment(\.rowEditing) private var row

    var body: some View {
        if let row, row[keyPath: part] != isDisabled { row[keyPath: part] = isDisabled }
        return content
    }
}

/// The buttons at the end of a row that is being edited.
struct _RowEditButtons: View {
    @ObservedObject var row: _RowEditing
    let index: Int
    let count: Int
    let onDelete: (@MainActor (IndexSet) -> Void)?
    let onMove: (@MainActor (IndexSet, Int) -> Void)?

    var body: some View {
        if let onMove, !row.isMoveDisabled {
            Button("↑") { if index > 0 { onMove(IndexSet(integer: index), index - 1) } }.disabled(index == 0)
            Button("↓") { if index + 1 < count { onMove(IndexSet(integer: index), index + 2) } }.disabled(index + 1 >= count)
        }
        if let onDelete, !row.isDeleteDisabled {
            Button("Delete", role: .destructive) { onDelete(IndexSet(integer: index)) }
        }
    }
}

public extension View {
    func deleteDisabled(_ isDisabled: Bool) -> some View {
        RowEditingView(content: self, part: \.isDeleteDisabled, isDisabled: isDisabled)
    }

    func moveDisabled(_ isDisabled: Bool) -> some View {
        RowEditingView(
            content: ModifierView(content: self) { if isDisabled, $0.movableRow != nil { $0.dragPayload = nil } },
            part: \.isMoveDisabled, isDisabled: isDisabled
        )
    }

    /// The row can't be selected.
    nonisolated func selectionDisabled(_ isDisabled: Bool = true) -> ModifierView<Self> {
        ModifierView(content: self) { if isDisabled { $0.listRowIndex = nil } }
    }

    /// Moves the focus to `value` when the view appears, unless something in it has the focus.
    nonisolated func defaultFocus<Value: Hashable>(
        _ binding: FocusState<Value>.Binding, _ value: Value, priority: DefaultFocusEvaluationPriority = .automatic
    ) -> some View {
        nonisolated(unsafe) let content = self, binding = binding, value = value
        return _DeferredView { content.focusOnAppear(binding, value) }
    }

    private func focusOnAppear<Value: Hashable>(_ binding: FocusState<Value>.Binding, _ value: Value) -> some View {
        onAppear {
            let now = binding.wrappedValue
            let mirror = Mirror(reflecting: now)
            if now as? Bool == false || (mirror.displayStyle == .optional && mirror.children.isEmpty) { binding.wrappedValue = value }
        }
    }

    func buttonBorderShape(_ shape: ButtonBorderShape) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.inheritedStyles.buttonBorderShape) { $0 = shape == .automatic ? nil : shape.name }
    }

    /// Whether a list, form or text editor has a background of its own.
    nonisolated func scrollContentBackground(_ visibility: Visibility) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ModifierView(content: self) { $0.hidesScrollBackground = visibility == .hidden }
    }

    /// Colors the navigation bar. Of other styles than colors, only their main color shows.
    func toolbarBackground<S: ShapeStyle>(_ style: S, for bars: ToolbarPlacement...) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #else
        if style.resolvedColorValue == nil { _hasNoEffectYet() }
        #endif
        return ModifierView(content: self) { $0.barBackground = style.resolvedColorValue }
    }

    /// Bars have a background only if a color is set, so only hiding that has an effect.
    func toolbarBackground(_ visibility: Visibility, for bars: ToolbarPlacement...) -> ModifierView<Self> {
        ModifierView(content: self) { if visibility == .hidden { $0.barBackground = nil } }
    }

    nonisolated func navigationSubtitle<S: StringProtocol>(_ subtitle: S) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        let text = String(subtitle)
        return ModifierView(content: self) { $0.navigationSubtitle = text }
    }

    nonisolated func navigationSubtitle(_ subtitle: Text) -> ModifierView<Self> { navigationSubtitle(subtitle.content) }

    /// Colors the sheet this view is in.
    nonisolated func presentationBackground<S: ShapeStyle>(_ style: S) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ModifierView(content: self) { $0.sheetBackground = style.resolvedColorValue }
    }

    nonisolated func presentationCornerRadius(_ radius: CGFloat?) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ModifierView(content: self) { $0.sheetCornerRadius = radius.map(Double.init) }
    }

    /// Turns the view in space. Around one axis exactly; around several, one after the other.
    nonisolated func rotation3DEffect(
        _ angle: Angle,
        axis: (x: CGFloat, y: CGFloat, z: CGFloat),
        anchor: UnitPoint = .center,
        anchorZ: CGFloat = 0,
        perspective: CGFloat = 1
    ) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        let length = (axis.x * axis.x + axis.y * axis.y + axis.z * axis.z).squareRoot()
        let degrees = length == 0 ? 0 : angle.degrees / Double(length)
        let x = degrees * Double(axis.x), y = degrees * Double(axis.y), z = degrees * Double(axis.z)
        return ModifierView(content: self) {
            $0.rotationX = x
            $0.rotationY = y
            if z != 0 { $0.rotationDegrees = z }
            $0.transformAnchor = anchor
        }
    }
}
