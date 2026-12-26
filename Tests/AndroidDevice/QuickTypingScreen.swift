import SwiftUI

/// Fields whose app takes its time over each change, or has its own mind about what was typed.
struct QuickTypingScreen: View {
    @State private var text = ""
    @State private var letters = ""
    @State private var filter = ""

    var body: some View {
        VStack(spacing: 20) {
            Text("found \(text)")
            TextField("Search", text: $text)
                .onChange(of: text) { Thread.sleep(forTimeInterval: 0.3) }
            // The list comes with the first letter, and changes how the stacks around the field share their room.
            VStack {
                TextField("Filter", text: $filter)
                if !filter.isEmpty { List(0..<3, id: \.self) { Text("row \($0) for \(filter)") } }
            }
            Text("kept \(letters)")
            TextField("Letters", text: Binding(get: { letters }, set: { letters = $0.filter(\.isLetter).uppercased() }))
        }
    }
}
