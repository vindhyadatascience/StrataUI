import SwiftUI
#if !os(iOS) && !os(macOS)
import TepCore

/// The documents of a window as tabs, which a person moves.
struct WindowTabsScreen: View {
    @State private var notes = ["Ape", "Bee", "Cat"]
    @State private var selected = "Ape"

    var body: some View {
        Text("shows \(selected) of \(notes.joined(separator: " "))")
            .windowTabs(
                notes.map { WindowTab(id: $0, title: $0) }, selection: $selected,
                close: { note in notes.removeAll { $0 == note } },
                move: { note, index in
                    notes.removeAll { $0 == note }
                    notes.insert(note, at: min(index, notes.count))
                }
            )
    }
}
#endif
