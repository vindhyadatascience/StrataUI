import SwiftUI

/// A window of the app's second scene. It has the app's own count, and one for itself.
struct PlotWindow: View {
    let number: Int
    @Binding var seeds: Int
    @State private var rakings = 0
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 12) {
            Text("plot \(number) has \(seeds) seeds, raked \(rakings)")
            Button("Sow \(number)") { seeds += 1 }
            Button("Rake \(number)") { rakings += 1 }
            ForEach(1..<4) { other in
                if other != number { Button("From \(number) to \(other)") { openWindow(id: "plot", value: other) } }
            }
            if number > 1 { Button("Clear 1 from \(number)") { dismissWindow(id: "plot", value: 1) } }
            Button("Leave \(number)") { dismiss() }
        }
    }
}

struct SeveralWindowsScreen: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(\.supportsMultipleWindows) private var hasSeveral

    var body: some View {
        Text(hasSeveral ? "real windows" : "sheets")
        Button("Open plot 1") { openWindow(id: "plot", value: 1) }
    }
}
