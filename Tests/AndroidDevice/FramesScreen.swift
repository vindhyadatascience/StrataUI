import Foundation
import SwiftUI

/// Something that moves for a second, and how often it was shown on its way.
struct FramesScreen: View {
    private final class Seen { var places: Set<Double> = [] }

    private final class Ticks { var count = 0 }

    private struct Watch: ViewModifier, Animatable {
        var place: Double
        let seen: Seen
        var animatableData: Double {
            get { place }
            set { place = newValue; seen.places.insert(newValue) }
        }
        func body(content: Content) -> some View { content.offset(x: place) }
    }

    @State private var isAway = false
    @State private var said = "still"
    @State private var seen = Seen()
    @State private var isPaused = true
    @State private var ticks = Ticks()
    @State private var ticked = "no ticks"

    private final class Halves { var seen = 0 }
    @State private var first = 0
    @State private var second = 0
    @State private var halves = Halves()

    /// Counts how often it is made between the two changes of a task.
    private func pair() -> Text {
        if first != second { halves.seen += 1 }
        return Text("pair \(first) \(second), \(halves.seen) halves")
    }

    private func tick() -> Text {
        ticks.count += 1
        return Text("clock")
    }

    var body: some View {
        VStack(spacing: 20) {
            Text("frames")
            Text("a").modifier(Watch(place: isAway ? 100 : 0, seen: seen))
            Button("Move") {
                withAnimation(.linear(duration: 1)) { isAway.toggle() } completion: { said = "frames shown: \(seen.places.count)" }
            }
            Text(said)
            TimelineView(.animation(paused: isPaused)) { _ in tick() }
            Button("Tick") {
                ticks.count = 0
                isPaused = false
                Task {
                    try? await Task.sleep(for: .seconds(2))
                    isPaused = true
                    ticked = "ticks: \(ticks.count)"
                }
            }
            Text(ticked)
            pair()
            Button("Pair") {
                Task {
                    try? await Task.sleep(for: .milliseconds(100))
                    first += 1
                    second += 1
                }
            }
        }
    }
}
