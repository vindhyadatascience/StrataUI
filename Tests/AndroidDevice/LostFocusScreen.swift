import SwiftUI

/// A field that has the focus is disabled, or goes away.
struct LostFocusScreen: View {
    @FocusState private var first: Bool
    @FocusState private var held: Bool
    @State private var isLocked = false
    @State private var isGone = false
    @State private var history = "nothing yet"

    var body: some View {
        VStack(spacing: 12) {
            Text("lost focus")
            Text("told: \(history)")
            HStack {
                Button("Lock") { isLocked.toggle() }
                Button("Remove") { isGone.toggle() }
                Button("Forget") { history = "nothing yet" }
            }
            TextField("first field", text: .constant("")).focused($first)
            if !isGone {
                TextField("held field", text: .constant("")).focused($held).disabled(isLocked)
            }
        }
        .onChange(of: first) { tell("first \(first)") }
        .onChange(of: held) { tell("held \(held)") }
    }

    private func tell(_ what: String) {
        history = history == "nothing yet" ? what : "\(history), \(what)"
    }
}
