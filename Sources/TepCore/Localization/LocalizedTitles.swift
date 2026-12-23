import Foundation

// The localized forms of the initializers and modifiers that take a title: a literal picks these, a
// `String` variable the originals, which are `@_disfavoredOverload` for that.

public extension Button {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        systemImage: String,
        role: ButtonRole? = nil,
        action: @escaping @MainActor () -> Void
    ) where LabelView == TepCore.Label<Text, Image> {
        self.init(titleKey.stringValue, systemImage: systemImage, role: role, action: action)
    }

    @_disfavoredOverload
    @MainActor init(
        _ titleKey: LocalizedStringKey,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) where LabelView == Text {
        self.init(titleKey.stringValue, role: role, action: action)
    }

    @_disfavoredOverload
    @MainActor init(
        _ titleKey: LocalizedStringKey,
        systemImage: String,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) where LabelView == TepCore.Label<Text, Image> {
        self.init(titleKey.stringValue, systemImage: systemImage, role: role, action: action)
    }
}

public extension ColorPicker {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Color>,
        supportsOpacity: Bool = true
    ) {
        self.init(titleKey.stringValue, selection: selection, supportsOpacity: supportsOpacity)
    }
}

public extension CommandMenu {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) {
        self.init(titleKey.stringValue, content: content)
    }
}

public extension ContentUnavailableView {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        systemImage: String,
        description: Text? = nil
    ) {
        self.init(titleKey.stringValue, systemImage: systemImage, description: description)
    }
}

public extension DisclosureGroup {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) where LabelView == Text {
        self.init(titleKey.stringValue, isExpanded: isExpanded, content: content)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) where LabelView == Text {
        self.init(titleKey.stringValue, content: content)
    }
}

public extension GroupBox {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) where LabelView == Text {
        self.init(titleKey.stringValue, content: content)
    }
}

public extension LabeledContent {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        value: String
    ) where LabelView == Text, Content == Text {
        self.init(titleKey.stringValue, value: value)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) where LabelView == Text {
        self.init(titleKey.stringValue, content: content)
    }
}

public extension Link {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        destination: URL
    ) where LabelView == Text {
        self.init(titleKey.stringValue, destination: destination)
    }
}

public extension Menu {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) where LabelView == Text {
        self.init(titleKey.stringValue, content: content)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) where LabelView == TepCore.Label<Text, Image> {
        self.init(titleKey.stringValue, systemImage: systemImage, content: content)
    }
}

public extension MenuBarExtra {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) where Label == TepCore.Label<Text, Image> {
        self.init(titleKey.stringValue, systemImage: systemImage, content: content)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        image: String,
        @ViewBuilder content: () -> Content
    ) where Label == TepCore.Label<Text, Image> {
        self.init(titleKey.stringValue, image: image, content: content)
    }
}

public extension MultiDatePicker {
    init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Set<DateComponents>>,
        in bounds: ClosedRange<Date>? = nil
    ) where Label == Text {
        self.init(titleKey.stringValue, selection: selection, in: bounds)
    }
}

public extension NavigationLink {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        @ViewBuilder destination: @escaping @MainActor () -> Destination
    ) where LabelView == Text {
        self.init(titleKey.stringValue, destination: destination)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        destination: Destination
    ) where LabelView == Text {
        self.init(titleKey.stringValue, destination: destination)
    }
}

public extension Picker {
    /// The symbol isn't shown yet: a picker's label is its title.
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        systemImage: String,
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        _ = systemImage
        self.init(titleKey.stringValue, selection: selection, content: content)
    }

    @_disfavoredOverload
    nonisolated init<S: StringProtocol>(
        _ title: S,
        systemImage: String,
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        _ = systemImage
        self.init(String(title), selection: selection, content: content)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(titleKey.stringValue, selection: selection, content: content)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<SelectionValue>,
        options: [(label: String, value: SelectionValue)]
    ) where Content == EmptyView {
        self.init(titleKey.stringValue, selection: selection, options: options)
    }
}

public extension ProgressView {
    nonisolated init(
        _ titleKey: LocalizedStringKey
    ) {
        self.init(titleKey.stringValue)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        value: Double?,
        total: Double = 1.0
    ) {
        self.init(titleKey.stringValue, value: value, total: total)
    }
}

public extension Section {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) where Parent == EmptyView, Footer == EmptyView {
        self.init(titleKey.stringValue, content: content)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) where Parent == EmptyView, Footer == EmptyView {
        self.init(titleKey.stringValue, isExpanded: isExpanded, content: content)
    }
}

public extension ShareLink {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        item: URL
    ) where LabelView == Text {
        self.init(titleKey.stringValue, item: item)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        item: String
    ) where LabelView == Text {
        self.init(titleKey.stringValue, item: item)
    }

    @_disfavoredOverload
    nonisolated init<Item, PreviewImage, PreviewIcon>(
        _ titleKey: LocalizedStringKey,
        item: Item,
        preview: SharePreview<PreviewImage, PreviewIcon>
    ) where LabelView == Text {
        self.init(titleKey.stringValue, item: item, preview: preview)
    }
}

public extension Stepper {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        value: Binding<Int>,
        in bounds: ClosedRange<Int>? = nil,
        step: Int = 1
    ) where LabelView == Text {
        self.init(titleKey.stringValue, value: value, in: bounds, step: step)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        value: Binding<Double>,
        in bounds: ClosedRange<Double>? = nil,
        step: Double = 1.0
    ) where LabelView == Text {
        self.init(titleKey.stringValue, value: value, in: bounds, step: step)
    }
}

public extension Tab {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        systemImage: String,
        value: Value,
        role: TabRole? = nil,
        @ViewBuilder content: () -> Content
    ) where LabelView == EmptyView {
        self.init(titleKey.stringValue, systemImage: systemImage, value: value, role: role, content: content)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        systemImage: String,
        role: TabRole? = nil,
        @ViewBuilder content: () -> Content
    ) where Value == Never, LabelView == EmptyView {
        self.init(titleKey.stringValue, systemImage: systemImage, role: role, content: content)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        image: String,
        value: Value,
        role: TabRole? = nil,
        @ViewBuilder content: () -> Content
    ) where LabelView == EmptyView {
        self.init(titleKey.stringValue, image: image, value: value, role: role, content: content)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        image: String,
        role: TabRole? = nil,
        @ViewBuilder content: () -> Content
    ) where Value == Never, LabelView == EmptyView {
        self.init(titleKey.stringValue, image: image, role: role, content: content)
    }

    nonisolated func badge(
        _ titleKey: LocalizedStringKey
    ) -> Tab<Value, Content, LabelView> {
        badge(titleKey.stringValue)
    }
}

public extension TabSection {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) where Header == EmptyView, Footer == EmptyView {
        self.init(titleKey.stringValue, content: content)
    }
}

public extension TableColumn {
    nonisolated init<Content: View>(
        _ titleKey: LocalizedStringKey,
        @ViewBuilder content: @escaping @MainActor (RowValue) -> Content
    ) {
        self.init(titleKey.stringValue, content: content)
    }

    nonisolated init<Value: Comparable, Content: View>(
        _ titleKey: LocalizedStringKey,
        value keyPath: KeyPath<RowValue, Value>,
        @ViewBuilder content: @escaping @MainActor (RowValue) -> Content
    ) {
        self.init(titleKey.stringValue, value: keyPath, content: content)
    }

    nonisolated init<Value, Comparator: SortComparator, Content: View>(
        _ titleKey: LocalizedStringKey,
        value keyPath: KeyPath<RowValue, Value>,
        comparator: Comparator,
        @ViewBuilder content: @escaping @MainActor (RowValue) -> Content
    ) where Comparator.Compared == Value {
        self.init(titleKey.stringValue, value: keyPath, comparator: comparator, content: content)
    }

    nonisolated init(
        _ titleKey: LocalizedStringKey,
        value keyPath: KeyPath<RowValue, String>
    ) {
        self.init(titleKey.stringValue, value: keyPath)
    }
}

public extension TepPhotosPicker {
    init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<TepPhotosPickerItem?>,
        matching filter: TepPhotosPickerFilter? = nil
    ) where Label == Text {
        self.init(titleKey.stringValue, selection: selection, matching: filter)
    }

    init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<[TepPhotosPickerItem]>,
        maxSelectionCount: Int? = nil,
        matching filter: TepPhotosPickerFilter? = nil
    ) where Label == Text {
        self.init(titleKey.stringValue, selection: selection, maxSelectionCount: maxSelectionCount, matching: filter)
    }
}

public extension TextField where Label == Text {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        text: Binding<String>,
        prompt: Text?,
        axis: Axis
    ) {
        self.init(titleKey.stringValue, text: text, prompt: prompt, axis: axis)
    }
}

public extension View {
    nonisolated func fileDialogConfirmationLabel(
        _ titleKey: LocalizedStringKey
    ) -> some View {
        fileDialogConfirmationLabel(titleKey.stringValue)
    }

    nonisolated func fileDialogMessage(
        _ titleKey: LocalizedStringKey
    ) -> some View {
        fileDialogMessage(titleKey.stringValue)
    }

    nonisolated func accessibilityCustomContent(
        _ titleKey: LocalizedStringKey,
        _ value: String,
        importance: AXCustomContent.Importance = .default
    ) -> Self {
        accessibilityCustomContent(titleKey.stringValue, value, importance: importance)
    }

    nonisolated func accessibilityRotor<EntryModel: Identifiable>(
        _ titleKey: LocalizedStringKey,
        entries: [EntryModel],
        entryLabel: KeyPath<EntryModel, String>
    ) -> Self {
        accessibilityRotor(titleKey.stringValue, entries: entries, entryLabel: entryLabel)
    }

    nonisolated func accessibilityRotor<EntryModel, ID: Hashable>(
        _ titleKey: LocalizedStringKey,
        entries: [EntryModel],
        entryID: KeyPath<EntryModel, ID>,
        entryLabel: KeyPath<EntryModel, String>
    ) -> Self {
        accessibilityRotor(titleKey.stringValue, entries: entries, entryID: entryID, entryLabel: entryLabel)
    }

    func badge(
        _ titleKey: LocalizedStringKey
    ) -> ModifierView<Self> {
        badge(titleKey.stringValue)
    }

    nonisolated func help(
        _ titleKey: LocalizedStringKey
    ) -> ModifierView<Self> {
        help(titleKey.stringValue)
    }

    func alert(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        message: String? = nil
    ) -> AlertPresentationView<Self, EmptyView, EmptyView> {
        alert(titleKey.stringValue, isPresented: isPresented, message: message)
    }

    func alert<Actions: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: @escaping @MainActor () -> Actions
    ) -> AlertPresentationView<Self, Actions, EmptyView> {
        alert(titleKey.stringValue, isPresented: isPresented, actions: actions)
    }

    func alert<Actions: View, Message: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: @escaping @MainActor () -> Actions,
        @ViewBuilder message: @escaping @MainActor () -> Message
    ) -> AlertPresentationView<Self, Actions, Message> {
        alert(titleKey.stringValue, isPresented: isPresented, actions: actions, message: message)
    }

    func alert<Actions: View, T>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        presenting data: T?,
        @ViewBuilder actions: @escaping @MainActor (T) -> Actions
    ) -> AlertPresentationView<Self, OptionalView<Actions>, EmptyView> {
        alert(titleKey.stringValue, isPresented: isPresented, presenting: data, actions: actions)
    }

    func alert<Actions: View, Message: View, T>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        presenting data: T?,
        @ViewBuilder actions: @escaping @MainActor (T) -> Actions,
        @ViewBuilder message: @escaping @MainActor (T) -> Message
    ) -> AlertPresentationView<Self, OptionalView<Actions>, OptionalView<Message>> {
        alert(titleKey.stringValue, isPresented: isPresented, presenting: data, actions: actions, message: message)
    }

    func confirmationDialog<Actions: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping @MainActor () -> Actions
    ) -> ConfirmationDialogPresentationView<Self, Actions, EmptyView> {
        confirmationDialog(titleKey.stringValue, isPresented: isPresented, titleVisibility: titleVisibility, actions: actions)
    }

    func confirmationDialog<Actions: View, Message: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping @MainActor () -> Actions,
        @ViewBuilder message: @escaping @MainActor () -> Message
    ) -> ConfirmationDialogPresentationView<Self, Actions, Message> {
        confirmationDialog(titleKey.stringValue, isPresented: isPresented, titleVisibility: titleVisibility, actions: actions, message: message)
    }

    func confirmationDialog<Actions: View, T>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping @MainActor (T) -> Actions
    ) -> ConfirmationDialogPresentationView<Self, OptionalView<Actions>, EmptyView> {
        confirmationDialog(titleKey.stringValue, isPresented: isPresented, titleVisibility: titleVisibility, presenting: data, actions: actions)
    }

    func confirmationDialog<Actions: View, Message: View, T>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping @MainActor (T) -> Actions,
        @ViewBuilder message: @escaping @MainActor (T) -> Message
    ) -> ConfirmationDialogPresentationView<Self, OptionalView<Actions>, OptionalView<Message>> {
        confirmationDialog(titleKey.stringValue, isPresented: isPresented, titleVisibility: titleVisibility, presenting: data, actions: actions, message: message)
    }

    func navigationBarTitle(
        _ titleKey: LocalizedStringKey
    ) -> ModifierView<Self> {
        navigationBarTitle(titleKey.stringValue)
    }

    func navigationBarTitle(
        _ titleKey: LocalizedStringKey,
        displayMode: NavigationBarItem.TitleDisplayMode
    ) -> ModifierView<ModifierView<Self>> {
        navigationBarTitle(titleKey.stringValue, displayMode: displayMode)
    }
}

public extension Window {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        id: String,
        @ViewBuilder content: @escaping @MainActor () -> Content
    ) {
        self.init(titleKey.stringValue, id: id, content: content)
    }
}

public extension WindowGroup {
    nonisolated init(
        _ titleKey: LocalizedStringKey,
        id: String? = nil,
        @ViewBuilder content: @escaping @MainActor () -> Content
    ) {
        self.init(titleKey.stringValue, id: id, content: content)
    }
}

public extension SharePreview {
    nonisolated init(_ titleKey: LocalizedStringKey, image: PreviewImage, icon: PreviewIcon) {
        self.init(titleKey.stringValue, image: image, icon: icon)
    }

    nonisolated init(_ titleKey: LocalizedStringKey, image: PreviewImage) where PreviewIcon == Never {
        self.init(titleKey.stringValue, image: image)
    }

    nonisolated init(_ titleKey: LocalizedStringKey, icon: PreviewIcon) where PreviewImage == Never {
        self.init(titleKey.stringValue, icon: icon)
    }

    nonisolated init(_ titleKey: LocalizedStringKey) where PreviewImage == Never, PreviewIcon == Never {
        self.init(titleKey.stringValue)
    }
}
