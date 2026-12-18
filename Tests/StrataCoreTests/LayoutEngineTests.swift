import Testing
@testable import StrataCore

@Suite("SwiftUI 3-Step Layout Engine")
struct LayoutEngineTests {

    @Test("HStack allocates least-flexible children first and gives remaining width to Spacer")
    func hStackSpacerFlexibility() {
        let leadingLabel = LayoutChild { _ in LayoutSize(width: 80, height: 24) }
        let spacer = LayoutChild { proposal in
            LayoutSize(width: proposal.width ?? 0, height: 0)
        }
        let trailingButton = LayoutChild { _ in LayoutSize(width: 60, height: 32) }

        let size = StackLayoutEngine.layoutHStack(
            children: [leadingLabel, spacer, trailingButton],
            in: ProposedViewSize(width: 300, height: 40),
            spacing: 10,
            alignment: .center
        )

        #expect(size == LayoutSize(width: 300, height: 32))
        // Leading label: x=0, width=80, centered vertically in height 32 -> y=4
        #expect(leadingLabel.placedRect == LayoutRect(x: 0, y: 4, width: 80, height: 24))
        // Spacer takes 300 - 80 - 60 - 20 (two 10pt gaps) = 140
        #expect(spacer.placedRect.size.width == 140)
        #expect(spacer.placedRect.origin.x == 90)
        // Trailing button: x = 90 + 140 + 10 = 240, width=60, y=0
        #expect(trailingButton.placedRect == LayoutRect(x: 240, y: 0, width: 60, height: 32))
    }

    @Test("VStack aligns children horizontally according to HorizontalAlignment")
    func vStackAlignment() {
        let wide = LayoutChild { _ in LayoutSize(width: 200, height: 20) }
        let narrow = LayoutChild { _ in LayoutSize(width: 80, height: 20) }

        let size = StackLayoutEngine.layoutVStack(
            children: [wide, narrow],
            in: ProposedViewSize(width: 300, height: nil),
            spacing: 8,
            alignment: .trailing
        )

        #expect(size == LayoutSize(width: 200, height: 48))
        #expect(wide.placedRect == LayoutRect(x: 0, y: 0, width: 200, height: 20))
        #expect(narrow.placedRect == LayoutRect(x: 120, y: 28, width: 80, height: 20))
    }

    @Test("ZStack sizes to largest child and aligns inner children")
    func zStackAlignment() {
        let backdrop = LayoutChild { _ in LayoutSize(width: 120, height: 80) }
        let badge = LayoutChild { _ in LayoutSize(width: 20, height: 20) }

        let size = StackLayoutEngine.layoutZStack(
            children: [backdrop, badge],
            in: ProposedViewSize(width: 200, height: 200),
            alignment: .bottomTrailing
        )

        #expect(size == LayoutSize(width: 120, height: 80))
        #expect(backdrop.placedRect == LayoutRect(x: 0, y: 0, width: 120, height: 80))
        #expect(badge.placedRect == LayoutRect(x: 100, y: 60, width: 20, height: 20))
    }

    @Test("Padding shrinks child proposal and offsets origin by EdgeInsets")
    func paddingLayout() {
        var receivedProposal: ProposedViewSize?
        let child = LayoutChild { proposal in
            receivedProposal = proposal
            return LayoutSize(width: 100, height: 40)
        }

        let insets = EdgeInsets(top: 10, leading: 16, bottom: 12, trailing: 16)
        let size = StackLayoutEngine.layoutPadding(
            child: child,
            insets: insets,
            in: ProposedViewSize(width: 200, height: 100)
        )

        #expect(receivedProposal == ProposedViewSize(width: 168, height: 78))
        #expect(size == LayoutSize(width: 132, height: 62))
        #expect(child.placedRect == LayoutRect(x: 16, y: 10, width: 100, height: 40))
    }

    @Test("Frame modifier supports maxWidth: .infinity expansion and alignment")
    func flexibleFrameExpansion() {
        let child = LayoutChild { _ in LayoutSize(width: 50, height: 20) }
        let constraints = FrameConstraints(maxWidth: .infinity, alignment: .leading)

        let size = StackLayoutEngine.layoutFrame(
            child: child,
            constraints: constraints,
            in: ProposedViewSize(width: 320, height: 100)
        )

        #expect(size == LayoutSize(width: 320, height: 20))
        #expect(child.placedRect == LayoutRect(x: 0, y: 0, width: 50, height: 20))
    }
}
