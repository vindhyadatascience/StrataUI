import SwiftUI

/// Sections with margins of their own, and headers with a least height.
struct ListSectionsScreen: View {
    @State private var isHigh = false

    var body: some View {
        VStack {
            Button("Higher") { isHigh = true }
            List {
                Section("First") { Text("one") }
                Section("Second") { Text("two") }.listSectionMargins(.horizontal, 60)
                Section { Text("three") } header: { Text("Third") }.listSectionMargins(.vertical, 50)
                Section("Fourth") { Text("four") }
            }
            .environment(\.defaultMinListHeaderHeight, isHigh ? 90 : nil)
        }
    }
}
