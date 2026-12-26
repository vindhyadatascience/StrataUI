import SwiftUI

/// A sheet that leaves the page behind it usable at its lower heights.
struct OpenSheetScreen: View {
    @State private var isPresented = false
    @State private var strokes = 0
    @State private var picks = 0

    var body: some View {
        VStack(spacing: 20) {
            Text("strokes \(strokes), picks \(picks)")
            Button("Draw") { strokes += 1 }
            Button("Panel") { isPresented = true }
            Spacer()
        }
        .sheet(isPresented: $isPresented) {
            VStack {
                Text("the panel")
                Button("Pick") { picks += 1 }
                ScrollView { ForEach(0..<40) { Text("color \($0)") } }
            }
            .presentationDetents([.height(220), .medium, .large])
            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        }
    }
}
