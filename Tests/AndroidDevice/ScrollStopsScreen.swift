import SwiftUI

/// Views that stop in the middle, one at a time, and scroll bars that show when asked.
struct ScrollStopsScreen: View {
    @State private var middle = 0
    @State private var single = 0
    @State private var flashes = 0
    @State private var free = ""
    @State private var locked = ""

    private var tiles: some View {
        HStack(spacing: 0) { ForEach(0..<20) { Text("\($0)").frame(width: 100, height: 60) } }.scrollTargetLayout()
    }

    private func both(_ name: String, tell: @escaping (String) -> Void) -> some View {
        ScrollView([.horizontal, .vertical]) { Color.blue.frame(width: 3000, height: 3000) }
            .onScrollGeometryChange(for: String.self, of: { "\($0.contentOffset.x > 20) \($0.contentOffset.y > 20)" }) { _, new in tell(new) }
            .frame(width: 150, height: 150)
            .accessibilityElement(children: .contain).accessibilityLabel(name)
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
            Text(verbatim: "free \(free)")
            HStack {
                both("free pane") { free = $0 }
                both("locked pane") { locked = $0 }.scrollGestureAxisLock(.directional)
            }
            Text(verbatim: "locked \(locked)")
            // Again and again for a while: a slow emulator takes its picture late.
            Button("Flash") {
                Task {
                    for _ in 0..<8 {
                        flashes += 1
                        try? await Task.sleep(for: .milliseconds(700))
                    }
                }
            }
            ScrollView { Color.white.frame(height: 2000) }
                .scrollIndicatorsFlash(trigger: flashes)
                .frame(width: 200, height: 200)
                .background(.white)
                .accessibilityElement(children: .contain).accessibilityLabel("bars")
        }
    }
}
