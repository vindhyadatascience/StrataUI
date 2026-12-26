import SwiftUI

/// A list with an index at its side.
struct ListIndexScreen: View {
    @State private var isHidden = false

    var body: some View {
        VStack {
            Button("Index") { isHidden.toggle() }
            List {
                ForEach(Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ").map(String.init), id: \.self) { letter in
                    Section("Names in \(letter)") { ForEach(1..<6) { Text("\(letter) name \($0)") } }.sectionIndexLabel(letter)
                }
            }
            .listSectionIndexVisibility(isHidden ? .hidden : .automatic)
        }
    }
}
