import SwiftUI

/// A layout of the app's own that puts views side by side and begins a new line when one doesn't fit.
struct OwnLayoutScreen: View {
    @State private var isLonger = false
    @State private var isShown = false

    private struct Wrapping: Layout {
        func places(_ width: CGFloat, _ subviews: Subviews) -> (size: CGSize, origins: [CGPoint]) {
            var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
            var origins: [CGPoint] = []
            for subview in subviews {
                let size = subview.sizeThatFits(.unspecified)
                if x > 0, x + size.width > width { (x, y, line) = (0, y + line + 10, 0) }
                origins.append(CGPoint(x: x, y: y))
                x += size.width + 10
                widest = max(widest, x - 10)
                line = max(line, size.height)
            }
            return (CGSize(width: widest, height: y + line), origins)
        }

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            places(proposal.width ?? .infinity, subviews).size
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            for (subview, origin) in zip(subviews, places(bounds.width, subviews).origins) {
                subview.place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), anchor: .topLeading,
                              proposal: ProposedViewSize(subview.sizeThatFits(.unspecified)))
            }
        }
    }

    /// Several views in one of the app's.
    private struct Words: View {
        let isLonger: Bool
        var body: some View {
            Text(isLonger ? "iiiiiiiiiiiiiiiiiiii" : "iiiii")
            Text("WWWWWWWWWW")
            Text("mm")
        }
    }

    var body: some View {
        VStack(spacing: 20) {
            Text("own layout")
            HStack {
                Button("Longer") { isLonger.toggle() }
                Button("Show") { isShown.toggle() }
            }
            Wrapping {
                Words(isLonger: isLonger)
                Color(red: 0, green: 0, blue: 1).frame(width: 60, height: 20).accessibilityLabel("box")
                Text("last")
            }
            .frame(width: 300)
            Text("below")
            if isShown {
                Wrapping { ForEach(0..<3, id: \.self) { Text("later \($0)").padding(.horizontal, 6) } }.frame(width: 300)
            }
        }
    }
}
