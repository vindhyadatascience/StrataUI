import SwiftUI

/// The system's Back in pages that are the app's own state.
struct BackScreen: View {
    @State private var page = 0
    @State private var leaves = false
    @State private var showsSheet = false
    @State private var path: [Int] = []

    var body: some View {
        VStack(spacing: 12) {
            Text("page \(page)")
            Button("Deeper") { page += 1 }
            Button("Sheet") { showsSheet = true }
            if page == 2 {
                Text("the inner part").onExitCommand { page = 10 }
            }
            NavigationStack(path: $path) {
                Button("Push") { path = [1] }.navigationDestination(for: Int.self) { _ in Text("pushed") }
            }
        }
        .onExitCommand(perform: page == 0 ? nil : { page = page == 10 ? 1 : 0 })
        .sheet(isPresented: $showsSheet) { Text("in the sheet") }
    }
}
