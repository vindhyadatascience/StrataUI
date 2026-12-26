import SwiftUI

/// Views that stop in the middle, one at a time, and scroll bars that show when asked.
struct ScrollStopsScreen: View {
    @State private var middle = 0
    @State private var single = 0
    @State private var flashes = 0

    private var tiles: some View {
        HStack(spacing: 0) { ForEach(0..<20) { Text("\($0)").frame(width: 100, height: 60) } }.scrollTargetLayout()
    }

    var body: some View {
        VStack {
            Text(verbatim: "middle \(middle) single \(single)")
            ScrollView(.horizontal) { tiles }
                .scrollTargetBehavior(.viewAligned(anchor: .center))
                .onScrollGeometryChange(for: Int.self, of: { Int($0.contentOffset.x.rounded()) }) { _, new in middle = new }
                .frame(width: 250).accessibilityElement(children: .contain).accessibilityLabel("middle tiles")
            ScrollView(.horizontal) { tiles }
                .scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne))
                .onScrollGeometryChange(for: Int.self, of: { Int($0.contentOffset.x.rounded()) }) { _, new in single = new }
                .frame(width: 250).accessibilityElement(children: .contain).accessibilityLabel("single tiles")
            Button("Flash") { flashes += 1 }
            ScrollView { Color.white.frame(height: 2000) }
                .scrollIndicatorsFlash(trigger: flashes)
                .frame(width: 200, height: 200)
                .background(.white)
                .accessibilityElement(children: .contain).accessibilityLabel("bars")
        }
    }
}
