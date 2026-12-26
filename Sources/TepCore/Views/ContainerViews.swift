// Core SwiftUI-compatible layout & adaptive navigation containers.

// MARK: - Stacks

public struct VStack<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated public let alignment: HorizontalAlignment
    nonisolated public let spacing: Double?
    nonisolated(unsafe) public let content: Content
    /// A `LazyVStack`.
    nonisolated(unsafe) var isLazy = false
    nonisolated(unsafe) var pinnedViews: PinnedScrollableViews = []
    nonisolated(unsafe) var sectionPart: SectionPart?

    nonisolated public init(
        alignment: HorizontalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing.map(Double.init)
        self.content = content()
    }

    /// All but what is in it. False if something else shows this. On its own, so that what it needs isn't on the
    /// stack while the views inside are made.
    @inline(never)
    private func showStack(
        on node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) -> Bool {
        if alignment.isCustom {
            _GuidedStack(axis: .vertical(alignment), spacing: spacing, content: content)
                .reconciled(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return false
        }
        if reconciler.boxesFrame(of: self, on: node, environment: environment, modifiers: modifiers) { return false }
        var props = WidgetProperties()
        props.horizontalAlignment = alignment
        props.spacing = spacing ?? 8
        modifiers.applying(to: &props, environment: environment)
        // A lazy stack is as wide as it can be, whatever rows it has built.
        if isLazy, props.frame == nil, props.fixedSizeHorizontal != true { props.frame = FrameConstraints(maxWidth: .infinity) }
        props.sectionPart = sectionPart
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .vStack, properties: props)
        )
        node.laysOutRowsLazily = isLazy
        node.pinnedViews = pinnedViews
        return true
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        guard showStack(on: node, reconciler: reconciler, environment: environment, modifiers: modifiers) else { return }
        var environment = environment
        environment.stackAlignment = (alignment, nil)
        let childIdentity = node.identity.appending(.slot(0))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
    }
}

public struct HStack<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated public let alignment: VerticalAlignment
    nonisolated public let spacing: Double?
    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) var pinnedViews: PinnedScrollableViews = []
    nonisolated(unsafe) var sectionPart: SectionPart?

    nonisolated public init(
        alignment: VerticalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing.map(Double.init)
        self.content = content()
    }

    /// All but what is in it. False if something else shows this. On its own, so that what it needs isn't on the
    /// stack while the views inside are made.
    @inline(never)
    private func showStack(
        on node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) -> Bool {
        if alignment.isCustom {
            _GuidedStack(axis: .horizontal(alignment), spacing: spacing, content: content)
                .reconciled(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return false
        }
        if reconciler.boxesFrame(of: self, on: node, environment: environment, modifiers: modifiers) { return false }
        var props = WidgetProperties()
        props.verticalAlignment = alignment
        props.spacing = spacing ?? 8
        modifiers.applying(to: &props, environment: environment)
        props.sectionPart = sectionPart
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .hStack, properties: props)
        )
        node.pinnedViews = pinnedViews
        return true
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        guard showStack(on: node, reconciler: reconciler, environment: environment, modifiers: modifiers) else { return }
        var environment = environment
        environment.stackAlignment = (nil, alignment)
        let childIdentity = node.identity.appending(.slot(0))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
    }
}

public struct ZStack<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated public let alignment: Alignment
    nonisolated(unsafe) public let content: Content
    /// Set by `.overlay` / `.background`: which child sizes the stack.
    nonisolated let sizedBy: String?
    /// Whether the last child cuts the others instead of covering them.
    nonisolated let isMask: Bool

    nonisolated public init(
        alignment: Alignment = .center,
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.content = content()
        self.sizedBy = nil
        self.isMask = false
    }

    nonisolated init(alignment: Alignment, sizedBy: String, isMask: Bool = false, @ViewBuilder content: () -> Content) {
        self.isMask = isMask
        self.alignment = alignment
        self.content = content()
        self.sizedBy = sizedBy
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if sizedBy == nil, alignment.isCustom {
            _GuidedStack(axis: .depth(alignment), content: content)
                .reconciled(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return
        }
        if reconciler.boxesFrame(of: self, on: node, environment: environment, modifiers: modifiers) { return }
        var props = WidgetProperties()
        props.alignment = alignment
        props.stackSizedBy = sizedBy
        if isMask { props.isMask = true }
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .zStack, properties: props)
        )
        var environment = environment
        environment.stackAlignment = (alignment.horizontal, alignment.vertical)
        let childIdentity = node.identity.appending(.slot(0))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
    }
}

// MARK: - ScrollView, List, Section, Group

public struct ScrollView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated public let axes: Axis.Set
    nonisolated public let showsIndicators: Bool
    nonisolated(unsafe) public let content: Content

    nonisolated public init(
        _ axes: Axis.Set = .vertical,
        showsIndicators: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.axes = axes
        self.showsIndicators = showsIndicators
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if !environment.scrollGeometrySinks.isEmpty {
            var childEnvironment = environment
            childEnvironment.scrollGeometrySinks = []
            let id = node.identity.appending(.slot(1))
            let tracked = reconciler.reconcile(
                view: _TrackedScrollView(scrollView: self, sinks: environment.scrollGeometrySinks),
                existing: node.childrenByIdentity[id],
                identity: id,
                environment: childEnvironment,
                modifiers: modifiers,
                parent: node
            )
            reconciler.replaceChildren(of: node, with: [tracked])
            return
        }
        var props = WidgetProperties()
        props.scrollAxes = axes
        if !showsIndicators || environment.hidesScrollIndicators(along: axes) { props.scrollIndicatorsHidden = true }
        if axes == [.horizontal, .vertical], environment.scrollGestureAxisLock == .directional { props.scrollLocksAxis = true }
        if let snap = modifiers.scrollSnap ?? environment.inheritedStyles.scrollSnap {
            props.scrollSnap = snap.kind
            props.scrollSnapAnchor = snap.anchor
            props.scrollSnapsByOne = snap.isByOne ? true : nil
        }
        var environment = environment
        environment.inheritedStyles.scrollSnap = nil
        _ScrollAnchors.take(modifiers, &environment, into: &props)
        var contentModifiers = ModifierContext()
        contentModifiers.padding = environment.inheritedStyles.contentMargins
        modifiers.applying(to: &props, environment: environment)

        let isHorizontal = axes == .horizontal
        let container = node.scrollContainer.flatMap { $0.isHorizontal == isHorizontal ? $0 : nil } ?? _ScrollContainer(isHorizontal: isHorizontal)
        node.scrollContainer = container
        let targets = environment.scrollTargets.forScrollView
        let visibility = environment.scrollTargets.visibilityForScrollView
        environment.scrollTargets = _ScrollTargetsScope(forLayout: targets, visibilityForLayout: visibility)
        for observer in visibility { observer.container = container }
        if !visibility.isEmpty { container.use() }
        if let targets {
            targets.container = container
            container.use()
        }
        container.onFirstUse = { [weak node] in node?.markDirty() }
        let sizeChanged: @MainActor (CGSize) -> Void = { [weak container] size in
            container?.size = size
            for observer in visibility { observer.schedule() }
        }
        environment.scrollContainer = container
        environment.coordinateSpaces[_ScrollContainer.space] = container.source
        if container.isUsed { props.positionSources = (props.positionSources ?? []) + [container.source] }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .scrollView, properties: props),
            geometryChanged: container.isUsed ? sizeChanged : nil
        )
        let childIdentity = node.identity.appending(.slot(0))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: environment,
            modifiers: contentModifiers,
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            self._reconcile(into: node, reconciler: reconciler, environment: node.environment, modifiers: modifiers)
            reconciler.propagateChildAttachmentUpward(from: node)
        }
    }
}

public struct List<SelectionValue: Hashable, Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private enum SelectionMode {
        case none
        case single(Binding<SelectionValue?>)
        case multiple(Binding<Set<SelectionValue>>)
    }

    private let selectionMode: SelectionMode
    nonisolated(unsafe) public let content: Content

    nonisolated public init(@ViewBuilder content: () -> Content) where SelectionValue == Never {
        self.selectionMode = .none
        self.content = content()
    }

    nonisolated public init(
        selection: Binding<SelectionValue?>,
        @ViewBuilder content: () -> Content
    ) {
        self.selectionMode = .single(selection)
        self.content = content()
    }

    nonisolated public init(
        selection: Binding<Set<SelectionValue>>,
        @ViewBuilder content: () -> Content
    ) {
        self.selectionMode = .multiple(selection)
        self.content = content()
    }

    nonisolated public init<Data: RandomAccessCollection, RowContent: View>(
        _ data: Data,
        @ViewBuilder rowContent: @escaping @MainActor (Data.Element) -> RowContent
    ) where SelectionValue == Never, Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, RowContent> {
        self.selectionMode = .none
        self.content = ForEach(data, content: rowContent)
    }

    nonisolated public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        @ViewBuilder rowContent: @escaping @MainActor (Data.Element) -> RowContent
    ) where SelectionValue == Never, Content == ForEach<Data, ID, RowContent> {
        self.selectionMode = .none
        self.content = ForEach(data, id: id, content: rowContent)
    }

    nonisolated public init<Data: RandomAccessCollection, RowContent: View>(
        _ data: Data,
        selection: Binding<SelectionValue?>,
        @ViewBuilder rowContent: @escaping @MainActor (Data.Element) -> RowContent
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, RowContent> {
        self.selectionMode = .single(selection)
        self.content = ForEach(data, content: rowContent)
    }

    nonisolated public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        selection: Binding<SelectionValue?>,
        @ViewBuilder rowContent: @escaping @MainActor (Data.Element) -> RowContent
    ) where Content == ForEach<Data, ID, RowContent> {
        self.selectionMode = .single(selection)
        self.content = ForEach(data, id: id, content: rowContent)
    }

    nonisolated public init<Data: RandomAccessCollection, RowContent: View>(
        _ data: Data,
        selection: Binding<Set<SelectionValue>>,
        @ViewBuilder rowContent: @escaping @MainActor (Data.Element) -> RowContent
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, RowContent> {
        self.selectionMode = .multiple(selection)
        self.content = ForEach(data, content: rowContent)
    }

    nonisolated public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        selection: Binding<Set<SelectionValue>>,
        @ViewBuilder rowContent: @escaping @MainActor (Data.Element) -> RowContent
    ) where Content == ForEach<Data, ID, RowContent> {
        self.selectionMode = .multiple(selection)
        self.content = ForEach(data, id: id, content: rowContent)
    }

    nonisolated public init<RowContent: View>(
        _ data: Range<Int>,
        @ViewBuilder rowContent: @escaping @MainActor (Int) -> RowContent
    ) where SelectionValue == Never, Content == ForEach<Range<Int>, Int, RowContent> {
        self.init(data, id: \.self, rowContent: rowContent)
    }

    nonisolated public init<RowContent: View>(
        _ data: Range<Int>,
        selection: Binding<SelectionValue?>,
        @ViewBuilder rowContent: @escaping @MainActor (Int) -> RowContent
    ) where Content == ForEach<Range<Int>, Int, RowContent> {
        self.init(data, id: \.self, selection: selection, rowContent: rowContent)
    }

    nonisolated public init<RowContent: View>(
        _ data: Range<Int>,
        selection: Binding<Set<SelectionValue>>,
        @ViewBuilder rowContent: @escaping @MainActor (Int) -> RowContent
    ) where Content == ForEach<Range<Int>, Int, RowContent> {
        self.init(data, id: \.self, selection: selection, rowContent: rowContent)
    }

    nonisolated public init<C: MutableCollection & RandomAccessCollection, RowContent: View>(
        _ data: Binding<C>,
        @ViewBuilder rowContent: @escaping (Binding<C.Element>) -> RowContent
    ) where SelectionValue == Never, C.Element: Identifiable, Content == ForEach<[_IndexedBindingElement<C.Index, C.Element.ID>], C.Element.ID, RowContent> {
        self.selectionMode = .none
        self.content = ForEach(data, content: rowContent)
    }

    nonisolated public init<C: MutableCollection & RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Binding<C>,
        id: KeyPath<C.Element, ID>,
        @ViewBuilder rowContent: @escaping (Binding<C.Element>) -> RowContent
    ) where SelectionValue == Never, Content == ForEach<[_IndexedBindingElement<C.Index, ID>], ID, RowContent> {
        self.selectionMode = .none
        self.content = ForEach(data, id: id, content: rowContent)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        var environment = environment
        _ScrollAnchors.take(modifiers, &environment, into: &props)
        props.scrollAlignment = nil
        if environment.hidesScrollIndicators(along: .vertical) { props.scrollIndicatorsHidden = true }
        modifiers.applying(to: &props, environment: environment)

        let entries: [_SelectionEntry]
        let selectionHandler: (@MainActor (Int) -> Void)?
        var rowEnvironment = environment
        let column = environment.selectingColumn
        rowEnvironment.selectingColumn = nil
        let selected: AnyHashable? = switch selectionMode {
        case .none: nil
        case .single(let binding): binding.wrappedValue.map(AnyHashable.init)
        case .multiple(let binding): AnyHashable(binding.wrappedValue)
        }
        let last = node.stateBackings[102] as? LastSelection
        if last == nil || last?.value != selected {
            node.stateBackings[102] = LastSelection(selected)
            switch selectionMode {
            case .none: break
            case .single(let binding):
                column?.select(selected == nil ? 0 : 1, isNew: last == nil) { binding.wrappedValue = nil }
            case .multiple(let binding):
                column?.select(binding.wrappedValue.count, isNew: last == nil) { binding.wrappedValue = [] }
            }
        }
        // The rows keep the list they were made with while nothing changes for them.
        let rows = node.stateBackings[103] as? _ListSelection ?? _ListSelection(of: SelectionValue.self)
        node.stateBackings[103] = rows
        if case .none = selectionMode {
            rowEnvironment.listSelection = nil
        } else {
            rowEnvironment.listSelection = rows
        }
        rowEnvironment.listOfRows = rowEnvironment.listSelection
        rowEnvironment.listOfSectionRows = rowEnvironment.listSelection
        rowEnvironment.listSectionMargins = nil // for sections, not for what they are in
        rowEnvironment.listOfTags = nil
        if case .multiple = selectionMode { rowEnvironment.listOfTags = rows }
        // What is read of a scroll view around the list isn't about scroll views in the rows.
        if !rowEnvironment.scrollGeometrySinks.isEmpty { rowEnvironment.scrollGeometrySinks = [] }
        switch selectionMode {
        case .none:
            entries = []
            selectionHandler = nil
        case .single(let binding):
            rows.update(select: { value in
                guard let selected = value.base as? SelectionValue else { return false }
                binding.wrappedValue = selected
                column?.advance() // also when it was selected already
                return true
            }, isSelected: { $0 == selected })
            entries = _extractEntries(from: content)
            if let selected = binding.wrappedValue {
                let boxed = AnyHashable(selected)
                props.selectedIndex = entries.firstIndex(where: { $0.tag == boxed })
            }
            selectionHandler = { idx in
                guard let value = rows.value(at: idx, in: entries)?.base as? SelectionValue else { return }
                binding.wrappedValue = value
                column?.advance()
            }
        case .multiple(let binding):
            let all = binding.wrappedValue
            rows.update(select: { value in
                guard let selected = value.base as? SelectionValue else { return false }
                binding.wrappedValue = [selected]
                return true
            }, isSelected: { value in (value.base as? SelectionValue).map(all.contains) ?? false })
            entries = _extractEntries(from: content)
            props.selectedIndices = entries.indices.filter { index in
                (entries[index].tag?.base as? SelectionValue).map(binding.wrappedValue.contains) ?? false
            }
            selectionHandler = { idx in
                if idx == -1 {
                    if !binding.wrappedValue.isEmpty { binding.wrappedValue = [] }
                    return
                }
                guard let value = rows.value(at: idx, in: entries)?.base as? SelectionValue else { return }
                var next = binding.wrappedValue
                if next.contains(value) {
                    next.remove(value)
                } else {
                    next.insert(value)
                }
                binding.wrappedValue = next
            }
        }

        rowEnvironment.selectionMenu = nil
        rowEnvironment.rowMenu = nil
        if let menu = environment.selectionMenu {
            let isEditing = environment.editMode?.wrappedValue.isEditing == true
            let selection: Set<AnyHashable> = switch selectionMode {
            case .none: []
            case .single(let binding): Set(binding.wrappedValue.map { [AnyHashable($0)] } ?? [])
            case .multiple(let binding): Set(binding.wrappedValue.map { AnyHashable($0) })
            }
            rowEnvironment.rowMenu = { menu.row($0, selection: selection, isEditing: isEditing) }
        }

        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .list, properties: props),
            selectionChanged: selectionHandler
        )
        node.laysOutRowsLazily = true
        let childIdentity = node.identity.appending(.slot(0))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: rowEnvironment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
    }
}

/// A `List(selection:)`, for its rows. It is one object while the list is there, so a row isn't
/// evaluated again only because the list was: just those that asked what is selected, when the
/// answer is another one.
@MainActor
final class _ListSelection {
    private let canSelect: (AnyHashable) -> Bool
    private var selectValue: @MainActor (AnyHashable) -> Bool = { _ in false }
    private var holds: (AnyHashable) -> Bool = { _ in false }
    /// The views that asked, and what they were told.
    private var askers: [UInt64: (node: () -> ViewNode?, answers: [AnyHashable: Bool])] = [:]

    init<Value: Hashable>(of type: Value.Type) { canSelect = { $0.base is Value } }

    /// Selects a value. False if it isn't of the type that this list selects.
    func select(_ value: AnyHashable) -> Bool { selectValue(value) }

    func isSelected(_ value: AnyHashable) -> Bool {
        let answer = holds(value)
        if let node = Reconciler.bindingReader {
            askers[node.nodeID, default: ({ [weak node] in node }, [:])].answers[value] = answer
        }
        return answer
    }

    /// Before the rows are evaluated with the list.
    func update(select: @escaping @MainActor (AnyHashable) -> Bool, isSelected: @escaping (AnyHashable) -> Bool) {
        selectValue = select
        holds = isSelected
        for (id, asker) in askers {
            guard let node = asker.node(), node.reconciler?.isMounted(node) == true else {
                askers[id] = nil
                continue
            }
            if asker.answers.contains(where: { isSelected($0.key) != $0.value }) {
                askers[id] = nil // it asks again
                node.markDirty()
            }
        }
    }

    // The rows that said which value they stand for. They are numbered from `first`, apart from
    // the positions that hosts with a list of their own report.
    private static let first = 1_000_000
    private var values: [AnyHashable] = []
    private var indexes: [AnyHashable: Int] = [:]

    func isSelected(rowAt index: Int) -> Bool {
        let row = index - Self.first
        return values.indices.contains(row) && isSelected(values[row])
    }

    /// The number of a row, if its value can be selected.
    func index(of value: AnyHashable) -> Int? {
        guard canSelect(value) else { return nil }
        if let index = indexes[value] { return index }
        let index = Self.first + values.count
        values.append(value)
        indexes[value] = index
        return index
    }

    func value(at index: Int, in entries: [_SelectionEntry]) -> AnyHashable? {
        if index >= Self.first { return values.indices.contains(index - Self.first) ? values[index - Self.first] : nil }
        return entries.indices.contains(index) ? entries[index].tag : nil
    }
}

private final class LastSelection {
    var value: AnyHashable?
    init(_ value: AnyHashable?) { self.value = value }
}

public struct Section<Parent: View, Content: View, Footer: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let header: String?
    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) let headerView: Parent?
    nonisolated(unsafe) let footerView: Footer?
    private let isExpandedBinding: Binding<Bool>?

    @_disfavoredOverload
    nonisolated public init(_ header: String? = nil, @ViewBuilder content: () -> Content) where Parent == EmptyView, Footer == EmptyView {
        self.header = header
        self.content = content()
        self.headerView = nil
        self.footerView = nil
        self.isExpandedBinding = nil
    }

    @_disfavoredOverload
    nonisolated public init(
        _ header: String,
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) where Parent == EmptyView, Footer == EmptyView {
        self.header = header
        self.content = content()
        self.headerView = nil
        self.footerView = nil
        self.isExpandedBinding = isExpanded
    }

    nonisolated public init(
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder header: () -> Parent
    ) where Footer == EmptyView {
        self.header = nil
        self.content = content()
        self.headerView = header()
        self.footerView = nil
        self.isExpandedBinding = isExpanded
    }

    nonisolated public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent) where Footer == EmptyView {
        self.header = nil
        self.content = content()
        self.headerView = header()
        self.footerView = nil
        self.isExpandedBinding = nil
    }

    nonisolated public init(@ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) where Parent == EmptyView {
        self.header = nil
        self.content = content()
        self.headerView = nil
        self.footerView = footer()
        self.isExpandedBinding = nil
    }

    nonisolated public init(
        @ViewBuilder content: () -> Content,
        @ViewBuilder header: () -> Parent,
        @ViewBuilder footer: () -> Footer
    ) {
        self.header = nil
        self.content = content()
        self.headerView = header()
        self.footerView = footer()
        self.isExpandedBinding = nil
    }

    nonisolated public init(header: Parent, @ViewBuilder content: () -> Content) where Footer == EmptyView {
        self.header = nil
        self.content = content()
        self.headerView = header
        self.footerView = nil
        self.isExpandedBinding = nil
    }

    nonisolated public init(header: Parent, footer: Footer, @ViewBuilder content: () -> Content) {
        self.header = nil
        self.content = content()
        self.headerView = header
        self.footerView = footer
        self.isExpandedBinding = nil
    }

    /// The same section with other rows.
    nonisolated func replacingContent<Rows: View>(_ makeRows: (Content) -> Rows) -> Section<Parent, Rows, Footer> {
        Section<Parent, Rows, Footer>(
            title: header, content: makeRows(content), headerView: headerView, footerView: footerView, isExpanded: isExpandedBinding
        )
    }

    nonisolated private init(title: String?, content: Content, headerView: Parent?, footerView: Footer?, isExpanded: Binding<Bool>?) {
        self.header = title
        self.content = content
        self.headerView = headerView
        self.footerView = footerView
        self.isExpandedBinding = isExpanded
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var environment = environment
        environment.listOfRows = environment.listOfSectionRows
        let isExpanded = isExpandedBinding?.wrappedValue ?? true
        if environment.isFormRow {
            let id = node.identity.appending(.slot(3))
            let rows = Group {
                if let headerView { headerView } else if let header, !header.isEmpty { Text(verbatim: header).fontWeight(.semibold) }
                if isExpanded { content }
                if let footerView { footerView }
            }
            let child = reconciler.reconcile(
                view: rows, existing: node.childrenByIdentity[id], identity: id,
                environment: environment, modifiers: modifiers, parent: node
            )
            reconciler.replaceChildren(of: node, with: [child])
            return
        }
        if let container = node.stackOfSections {
            let id = node.identity.appending(.slot(4))
            let title = header.flatMap { $0.isEmpty ? nil : Text(verbatim: $0) }
            func section(_ header: (some View)?) -> AnyView {
                AnyView(StackSection(
                    header: header, rows: isExpanded ? content : nil,
                    footer: Footer.self == EmptyView.self ? nil : footerView, container: container
                ))
            }
            let child = reconciler.reconcile(
                view: headerView != nil && Parent.self != EmptyView.self ? section(headerView) : section(title),
                existing: node.childrenByIdentity[id], identity: id,
                environment: environment, modifiers: modifiers, parent: node
            )
            reconciler.replaceChildren(of: node, with: [child])
            return
        }
        let isInListOrForm = node.isInListOrForm
        let margins = isInListOrForm ? environment.listSectionMargins : nil
        environment.listSectionMargins = nil
        // One with a height has its content at the bottom, next to the rows.
        let headerHeight = isInListOrForm ? environment.defaultMinListHeaderHeight : nil
        let isProminent = isInListOrForm && environment.headerProminence == .increased
        let framesTitle = (headerHeight != nil || isProminent) && headerView == nil && header?.isEmpty == false
        var props = WidgetProperties()
        props.title = framesTitle ? nil : header
        props.isExpanded = isExpanded
        props.sectionHasHeaderView = headerView != nil || framesTitle ? true : nil
        props.sectionHasFooterView = footerView != nil && Footer.self != EmptyView.self ? true : nil
        props.isCollapsible = isExpandedBinding != nil ? true : nil
        modifiers.applying(to: &props, environment: environment)
        if let margins {
            let own = props.padding ?? .zero
            props.padding = EdgeInsets(
                top: own.top + margins.top, leading: own.leading + margins.leading,
                bottom: own.bottom + margins.bottom, trailing: own.trailing + margins.trailing)
        }
        let binding = isExpandedBinding
        let boolHandler: (@MainActor (Bool) -> Void)? = if let binding {
            { @MainActor newValue in binding.wrappedValue = newValue }
        } else {
            nil
        }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .section, properties: props),
            boolChanged: boolHandler
        )
        node.laysOutRowsLazily = node.parent?.nearestWidgetNode?.laysOutRowsLazily == true
        var attached: [ViewNode] = []
        var edgeEnvironment = environment
        edgeEnvironment.rowBackground = nil // headers and footers aren't rows
        var shownHeader = framesTitle ? AnyView(Text(verbatim: header ?? "").fontWeight(.semibold)) : headerView.map { AnyView($0) }
        if isProminent { shownHeader = shownHeader.map { AnyView($0.font(.title3.weight(.semibold)).foregroundStyle(.primary)) } }
        if let headerHeight { shownHeader = shownHeader.map { AnyView($0.frame(minHeight: headerHeight, alignment: .bottomLeading)) } }
        if let shownHeader {
            let headerID = node.identity.appending(.slot(1))
            let headerNode = reconciler.reconcile(
                view: shownHeader,
                existing: node.childrenByIdentity[headerID],
                identity: headerID,
                environment: edgeEnvironment,
                modifiers: ModifierContext(),
                parent: node
            )
            attached.append(headerNode)
        }
        if isExpanded {
            let childIdentity = node.identity.appending(.slot(0))
            let existing = node.childrenByIdentity[childIdentity]
            let childNode = reconciler.reconcile(
                view: content,
                existing: existing,
                identity: childIdentity,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            attached.append(childNode)
        }
        if let footerView {
            let footerID = node.identity.appending(.slot(2))
            // In a list or form it is a small, secondary note, unless it sets a style of its own.
            let footerNode = reconciler.reconcile(
                view: node.isInListOrForm ? AnyView(footerView.font(.footnote).foregroundStyle(.secondary)) : AnyView(footerView),
                existing: node.childrenByIdentity[footerID],
                identity: footerID,
                environment: edgeEnvironment,
                modifiers: ModifierContext(),
                parent: node
            )
            attached.append(footerNode)
        }
        reconciler.attachChildren(attached, to: node)
    }
}

public struct Group<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content

    nonisolated public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        // Transparent container: forwards environment and modifiers to its children.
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

extension Reconciler {
    /// Gives `node` a group with the frame, and what is drawn around it, with `stack` in it.
    fileprivate func boxesFrame(of stack: some View, on node: ViewNode, environment: EnvironmentValues, modifiers: ModifierContext) -> Bool {
        guard backend.boxesFramedStacks, modifiers.frame != nil else { return false }
        let (box, rest) = modifiers.splitForBox()
        var props = WidgetProperties()
        box.applying(to: &props, environment: environment)
        props.font = nil
        props.foregroundColor = nil
        _ = upsertWidget(on: node, descriptor: WidgetDescriptor(kind: .group, properties: props))
        let identity = node.identity.appending(.slot(0))
        let child = reconcile(
            view: stack, existing: node.childrenByIdentity[identity], identity: identity, environment: environment, modifiers: rest, parent: node)
        attachChildren([child], to: node)
        return true
    }
}
