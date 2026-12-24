// A `Section` in a stack or grid has no look of its own: its header, rows and footer are views like the others there.
// In a grid the header and footer are as wide as the grid. Lazy stacks and grids can keep them in view.

/// What a widget is in the section of a stack or grid.
public enum SectionPart: String, Hashable, Sendable, Codable {
    /// The stack around a section. In a grid it takes a row (or column) of its own.
    case section
    case header, footer
    /// These stay in view while the scroll view shows any of their section.
    case pinnedHeader, pinnedFooter

    public var isPinned: Bool { self == .pinnedHeader || self == .pinnedFooter }
}

/// The grid that sections are in, as each has one like it for its rows.
struct SectionGrid {
    var tracks: [GridItem]
    var spacing: Double?
    var horizontal: HorizontalAlignment = .center
    var vertical: VerticalAlignment = .center
    var isVertical: Bool
    var viewportWidth: CGFloat
}

extension ViewNode {
    /// The stack or grid that a section here is in; nil if a list, form, menu or other container is closer.
    var stackOfSections: ViewNode? {
        var cursor = parent
        while let current = cursor {
            switch current.lastDescriptor?.kind {
            case .vStack, .hStack, .lazyVGrid, .lazyHGrid, .scrollView: return current
            case nil, .group, .zStack: cursor = current.parent
            default: return nil
            }
        }
        return nil
    }
}

/// The header or footer of a section, in a widget of its own that the host can move.
private struct SectionPartView<Content: View>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let part: SectionPart
    let content: Content

    func _reconcile(into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext) {
        var props = WidgetProperties()
        props.sectionPart = part
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(on: node, descriptor: WidgetDescriptor(kind: .group, properties: props))
        let id = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: content, existing: node.childrenByIdentity[id], identity: id,
            environment: environment, modifiers: ModifierContext(), parent: node
        )
        reconciler.attachChildren([child], to: node)
    }
}

/// A section in `container`, which is a stack, a grid or a scroll view.
struct StackSection<Header: View, Rows: View, Footer: View>: View {
    let header: Header?
    let rows: Rows?
    let footer: Footer?
    let container: ViewNode

    private var pins: PinnedScrollableViews { container.pinnedViews }

    var body: some View {
        let around = container.lastDescriptor?.properties
        if let grid = container.sectionGrid {
            if grid.isVertical {
                stack(vertical: true, alignment: (grid.horizontal, .center), spacing: grid.spacing) {
                    LazyVGrid(columns: grid.tracks, alignment: grid.horizontal, spacing: grid.spacing) { rows }
                }
                .environment(\.viewportWidth, grid.viewportWidth)
            } else {
                stack(vertical: false, alignment: (.center, grid.vertical), spacing: grid.spacing) {
                    LazyHGrid(rows: grid.tracks, alignment: grid.vertical, spacing: grid.spacing) { rows }
                }
            }
        } else if !pins.isEmpty {
            let isVertical = container.lastDescriptor?.kind != .hStack
            let alignment = (around?.horizontalAlignment ?? .center, around?.verticalAlignment ?? .center)
            stack(vertical: isVertical, alignment: alignment, spacing: around?.spacing) {
                if isVertical {
                    LazyVStack(alignment: alignment.0, spacing: around?.spacing.map { CGFloat($0) }) { rows }
                } else {
                    HStack(alignment: alignment.1, spacing: around?.spacing.map { CGFloat($0) }) { rows }
                }
            }
        } else if container.lastDescriptor?.kind == .scrollView {
            VStack { plain }
        } else {
            plain
        }
    }

    @ViewBuilder private var plain: some View {
        header
        rows
        footer
    }

    @ViewBuilder private func stack(
        vertical: Bool, alignment: (HorizontalAlignment, VerticalAlignment), spacing: Double?, @ViewBuilder rows: () -> some View
    ) -> some View {
        let parts = Group {
            if let header { SectionPartView(part: pins.contains(.sectionHeaders) ? .pinnedHeader : .header, content: header) }
            if self.rows != nil { rows() }
            if let footer { SectionPartView(part: pins.contains(.sectionFooters) ? .pinnedFooter : .footer, content: footer) }
        }
        if vertical {
            sectionStack(alignment.0, spacing, parts)
        } else {
            sectionRow(alignment.1, spacing, parts)
        }
    }

    private func sectionStack(_ alignment: HorizontalAlignment, _ spacing: Double?, _ parts: some View) -> some View {
        var stack = VStack(alignment: alignment, spacing: spacing.map { CGFloat($0) }) { parts }
        stack.isLazy = true
        stack.sectionPart = .section
        return stack
    }

    private func sectionRow(_ alignment: VerticalAlignment, _ spacing: Double?, _ parts: some View) -> some View {
        var stack = HStack(alignment: alignment, spacing: spacing.map { CGFloat($0) }) { parts }
        stack.sectionPart = .section
        return stack
    }
}
