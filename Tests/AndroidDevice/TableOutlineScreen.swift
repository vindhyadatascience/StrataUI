import SwiftUI

/// A table whose rows open.
struct TableOutlineScreen: View {
    struct Folder: Identifiable {
        let id: String
        var size = 0
        var children: [Folder]?
    }

    private let folders = [
        Folder(id: "Garden", size: 30, children: [Folder(id: "Roses", size: 10), Folder(id: "Trees", size: 20, children: [Folder(id: "Oak", size: 20)])]),
        Folder(id: "Notes", size: 4),
    ]
    @State private var chosen: String?

    var body: some View {
        VStack {
            Text("chosen \(chosen ?? "none")")
            Table(folders, children: \.children, selection: $chosen) {
                TableColumn("Name") { Text($0.id) }
                TableColumn("Size") { Text("\($0.size) kB") }
            }
        }
    }
}
