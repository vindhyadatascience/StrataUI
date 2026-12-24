/// Pure-Swift implementation of SwiftUI's 3-step propose-and-report layout protocol
/// for `VStack`, `HStack`, `ZStack`, `Padding`, and `Frame`.
///
/// Both `SkipWinUI` (via `Panel.MeasureOverride`/`ArrangeOverride`) and `SkipGTK`
/// (via `GtkLayoutManager.measure`/`allocate`) can delegate custom SwiftUI layout
/// passes to this solver so layout behavior stays identical across desktop platforms.
public final class LayoutChild {
    public let priority: Double
    private let measureBlock: (ProposedViewSize) -> LayoutSize
    public private(set) var placedRect: LayoutRect = .zero

    public init(priority: Double = 0, measure: @escaping (ProposedViewSize) -> LayoutSize) {
        self.priority = priority
        self.measureBlock = measure
    }

    public func sizeThatFits(_ proposal: ProposedViewSize) -> LayoutSize {
        measureBlock(proposal)
    }

    public func place(at origin: LayoutPoint, size: LayoutSize) {
        self.placedRect = LayoutRect(origin: origin, size: size)
    }
}

public enum StackLayoutEngine {

    // MARK: - HStack

    /// Solves SwiftUI's horizontal stack layout:
    /// 1. Computes each child's horizontal flexibility (`maxWidth - minWidth`).
    /// 2. Distributes remaining width (after spacing) in ascending flexibility order
    ///    (descending layout priority first, then least flexible first).
    /// 3. Places children left-to-right with `spacing` and vertical `alignment`.
    @discardableResult
    public static func layoutHStack(
        children: [LayoutChild],
        in proposal: ProposedViewSize,
        spacing: Double = 8,
        alignment: VerticalAlignment = .center
    ) -> LayoutSize {
        guard !children.isEmpty else { return .zero }

        let totalSpacing = spacing * Double(max(0, children.count - 1))

        // Unspecified width → measure every child at its ideal width.
        guard let proposedWidthCG = proposal.width, proposedWidthCG.isFinite else {
            let sizes = children.map { child in
                child.sizeThatFits(ProposedViewSize(width: nil, height: proposal.height))
            }
            let totalW = sizes.reduce(0) { $0 + $1.width } + totalSpacing
            let maxH = sizes.map(\.height).max() ?? 0
            placeHorizontally(children: children, sizes: sizes, totalHeight: maxH, spacing: spacing, alignment: alignment)
            return LayoutSize(width: totalW, height: maxH)
        }
        let proposedWidth = Double(proposedWidthCG)

        // Measure min & max widths for flexibility sorting.
        struct ChildMetric {
            let index: Int
            let priority: Double
            let flexibility: Double
        }

        let metrics: [ChildMetric] = children.enumerated().map { idx, child in
            let minW = child.sizeThatFits(ProposedViewSize(width: 0, height: proposal.height)).width
            let maxW = child.sizeThatFits(ProposedViewSize(width: .infinity, height: proposal.height)).width
            let flex = max(0, (maxW.isFinite ? maxW : 1e9) - minW)
            return ChildMetric(index: idx, priority: child.priority, flexibility: flex)
        }

        let order = metrics.sorted { lhs, rhs in
            if lhs.priority != rhs.priority {
                return lhs.priority > rhs.priority
            }
            if lhs.flexibility != rhs.flexibility {
                return lhs.flexibility < rhs.flexibility
            }
            return lhs.index < rhs.index
        }

        var remainingWidth = max(0, proposedWidth - totalSpacing)
        var remainingCount = children.count
        var sizes = Array(repeating: LayoutSize.zero, count: children.count)

        for item in order {
            let share = remainingCount > 0 ? remainingWidth / Double(remainingCount) : 0
            let fitted = children[item.index].sizeThatFits(
                ProposedViewSize(width: CGFloat(max(0, share)), height: proposal.height)
            )
            sizes[item.index] = fitted
            remainingWidth = max(0, remainingWidth - fitted.width)
            remainingCount -= 1
        }

        let totalW = sizes.reduce(0) { $0 + $1.width } + totalSpacing
        let maxH = sizes.map(\.height).max() ?? 0
        placeHorizontally(children: children, sizes: sizes, totalHeight: maxH, spacing: spacing, alignment: alignment)
        return LayoutSize(width: totalW, height: maxH)
    }

    private static func placeHorizontally(
        children: [LayoutChild],
        sizes: [LayoutSize],
        totalHeight: Double,
        spacing: Double,
        alignment: VerticalAlignment
    ) {
        var cursorX = 0.0
        for (idx, child) in children.enumerated() {
            let size = sizes[idx]
            let y: Double
            switch alignment.kind {
            case .top, .firstTextBaseline: y = 0
            case .center: y = (totalHeight - size.height) / 2.0
            case .bottom, .lastTextBaseline: y = totalHeight - size.height
            }
            child.place(at: LayoutPoint(x: cursorX, y: y), size: size)
            cursorX += size.width + spacing
        }
    }

    // MARK: - VStack

    /// Solves SwiftUI's vertical stack layout using the symmetric flexibility algorithm.
    @discardableResult
    public static func layoutVStack(
        children: [LayoutChild],
        in proposal: ProposedViewSize,
        spacing: Double = 8,
        alignment: HorizontalAlignment = .center
    ) -> LayoutSize {
        guard !children.isEmpty else { return .zero }

        let totalSpacing = spacing * Double(max(0, children.count - 1))

        guard let proposedHeightCG = proposal.height, proposedHeightCG.isFinite else {
            let sizes = children.map { child in
                child.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
            }
            let maxW = sizes.map(\.width).max() ?? 0
            let totalH = sizes.reduce(0) { $0 + $1.height } + totalSpacing
            placeVertically(children: children, sizes: sizes, totalWidth: maxW, spacing: spacing, alignment: alignment)
            return LayoutSize(width: maxW, height: totalH)
        }
        let proposedHeight = Double(proposedHeightCG)

        struct ChildMetric {
            let index: Int
            let priority: Double
            let flexibility: Double
        }

        let metrics: [ChildMetric] = children.enumerated().map { idx, child in
            let minH = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: 0)).height
            let maxH = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: .infinity)).height
            let flex = max(0, (maxH.isFinite ? maxH : 1e9) - minH)
            return ChildMetric(index: idx, priority: child.priority, flexibility: flex)
        }

        let order = metrics.sorted { lhs, rhs in
            if lhs.priority != rhs.priority {
                return lhs.priority > rhs.priority
            }
            if lhs.flexibility != rhs.flexibility {
                return lhs.flexibility < rhs.flexibility
            }
            return lhs.index < rhs.index
        }

        var remainingHeight = max(0, proposedHeight - totalSpacing)
        var remainingCount = children.count
        var sizes = Array(repeating: LayoutSize.zero, count: children.count)

        for item in order {
            let share = remainingCount > 0 ? remainingHeight / Double(remainingCount) : 0
            let fitted = children[item.index].sizeThatFits(
                ProposedViewSize(width: proposal.width, height: CGFloat(max(0, share)))
            )
            sizes[item.index] = fitted
            remainingHeight = max(0, remainingHeight - fitted.height)
            remainingCount -= 1
        }

        let maxW = sizes.map(\.width).max() ?? 0
        let totalH = sizes.reduce(0) { $0 + $1.height } + totalSpacing
        placeVertically(children: children, sizes: sizes, totalWidth: maxW, spacing: spacing, alignment: alignment)
        return LayoutSize(width: maxW, height: totalH)
    }

    private static func placeVertically(
        children: [LayoutChild],
        sizes: [LayoutSize],
        totalWidth: Double,
        spacing: Double,
        alignment: HorizontalAlignment
    ) {
        var cursorY = 0.0
        for (idx, child) in children.enumerated() {
            let size = sizes[idx]
            let x: Double
            switch alignment.kind {
            case .leading, .listRowSeparatorLeading: x = 0
            case .center: x = (totalWidth - size.width) / 2.0
            case .trailing, .listRowSeparatorTrailing: x = totalWidth - size.width
            }
            child.place(at: LayoutPoint(x: x, y: cursorY), size: size)
            cursorY += size.height + spacing
        }
    }

    // MARK: - ZStack

    @discardableResult
    public static func layoutZStack(
        children: [LayoutChild],
        in proposal: ProposedViewSize,
        alignment: Alignment = .center
    ) -> LayoutSize {
        guard !children.isEmpty else { return .zero }

        let sizes = children.map { $0.sizeThatFits(proposal) }
        let maxW = sizes.map(\.width).max() ?? 0
        let maxH = sizes.map(\.height).max() ?? 0

        for (idx, child) in children.enumerated() {
            let size = sizes[idx]
            let origin = alignedOrigin(childSize: size, containerSize: LayoutSize(width: maxW, height: maxH), alignment: alignment)
            child.place(at: origin, size: size)
        }
        return LayoutSize(width: maxW, height: maxH)
    }

    // MARK: - Padding & Frame Modifiers

    @discardableResult
    public static func layoutPadding(
        child: LayoutChild,
        insets: EdgeInsets,
        in proposal: ProposedViewSize
    ) -> LayoutSize {
        let hInset = Double(insets.leading + insets.trailing)
        let vInset = Double(insets.top + insets.bottom)
        let childProposal = ProposedViewSize(
            width: proposal.width.map { $0.isFinite ? CGFloat(max(0, Double($0) - hInset)) : $0 },
            height: proposal.height.map { $0.isFinite ? CGFloat(max(0, Double($0) - vInset)) : $0 }
        )
        let childSize = child.sizeThatFits(childProposal)
        child.place(at: LayoutPoint(x: Double(insets.leading), y: Double(insets.top)), size: childSize)
        return LayoutSize(width: childSize.width + hInset, height: childSize.height + vInset)
    }

    @discardableResult
    public static func layoutFrame(
        child: LayoutChild,
        constraints: FrameConstraints,
        in proposal: ProposedViewSize
    ) -> LayoutSize {
        let proposedWidthDouble = proposal.width.map(Double.init)
        let proposedHeightDouble = proposal.height.map(Double.init)

        let proposedW: Double?
        if let fixedW = constraints.width {
            proposedW = fixedW
        } else {
            proposedW = clampProposal(proposedWidthDouble, minVal: constraints.minWidth, idealVal: constraints.idealWidth, maxVal: constraints.maxWidth)
        }

        let proposedH: Double?
        if let fixedH = constraints.height {
            proposedH = fixedH
        } else {
            proposedH = clampProposal(proposedHeightDouble, minVal: constraints.minHeight, idealVal: constraints.idealHeight, maxVal: constraints.maxHeight)
        }

        let childSize = child.sizeThatFits(
            ProposedViewSize(
                width: proposedW.map { CGFloat($0) },
                height: proposedH.map { CGFloat($0) }
            )
        )

        let finalW = resolveDimension(
            fixed: constraints.width,
            minVal: constraints.minWidth,
            maxVal: constraints.maxWidth,
            proposed: proposedWidthDouble,
            child: childSize.width
        )
        let finalH = resolveDimension(
            fixed: constraints.height,
            minVal: constraints.minHeight,
            maxVal: constraints.maxHeight,
            proposed: proposedHeightDouble,
            child: childSize.height
        )

        let containerSize = LayoutSize(width: finalW, height: finalH)
        let origin = alignedOrigin(childSize: childSize, containerSize: containerSize, alignment: constraints.alignment)
        child.place(at: origin, size: childSize)
        return containerSize
    }

    private static func clampProposal(_ proposed: Double?, minVal: Double?, idealVal: Double?, maxVal: Double?) -> Double? {
        guard var value = proposed else {
            return idealVal
        }
        if let minVal, value < minVal { value = minVal }
        if let maxVal, maxVal.isFinite, value > maxVal { value = maxVal }
        return value
    }

    private static func resolveDimension(
        fixed: Double?,
        minVal: Double?,
        maxVal: Double?,
        proposed: Double?,
        child: Double
    ) -> Double {
        if let fixed { return fixed }
        var result = child
        if let maxVal, maxVal == .infinity, let proposed, proposed.isFinite {
            result = max(result, proposed)
        }
        if let minVal { result = max(result, minVal) }
        if let maxVal, maxVal.isFinite { result = min(result, maxVal) }
        return result
    }

    public static func alignedOrigin(
        childSize: LayoutSize,
        containerSize: LayoutSize,
        alignment: Alignment
    ) -> LayoutPoint {
        let x: Double
        switch alignment.horizontal.kind {
        case .leading, .listRowSeparatorLeading: x = 0
        case .center: x = (containerSize.width - childSize.width) / 2.0
        case .trailing, .listRowSeparatorTrailing: x = containerSize.width - childSize.width
        }
        let y: Double
        switch alignment.vertical.kind {
        case .top, .firstTextBaseline: y = 0
        case .center: y = (containerSize.height - childSize.height) / 2.0
        case .bottom, .lastTextBaseline: y = containerSize.height - childSize.height
        }
        return LayoutPoint(x: x, y: y)
    }
}
