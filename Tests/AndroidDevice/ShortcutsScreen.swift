import SwiftUI

/// Buttons that are pressed with keys other than letters.
struct ShortcutsScreen: View {
    @State private var log = "none"

    var body: some View {
        VStack {
            Text("used \(log)")
            Button("Up") { log += " up" }.keyboardShortcut(.upArrow)
            Button("Bracket") { log += " bracket" }.keyboardShortcut("[")
            Button("Larger") { log += " larger" }.keyboardShortcut("+")
            Button("Smaller") { log += " smaller" }.keyboardShortcut("-")
            Button("Shifted") { log += " shifted" }.keyboardShortcut(.leftArrow, modifiers: [.command, .shift])
        }
    }
}
