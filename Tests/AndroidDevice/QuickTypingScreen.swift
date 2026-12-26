import SwiftUI

/// Fields whose app takes its time over each change, or has its own mind about what was typed.
struct QuickTypingScreen: View {
    @State private var text = ""
    @State private var letters = ""

    var body: some View {
        VStack(spacing: 20) {
            Text("found \(text)")
            TextField("Search", text: $text)
                .onChange(of: text) { Thread.sleep(forTimeInterval: 0.3) }
            Text("kept \(letters)")
            TextField("Letters", text: Binding(get: { letters }, set: { letters = $0.filter(\.isLetter).uppercased() }))
        }
    }
}
