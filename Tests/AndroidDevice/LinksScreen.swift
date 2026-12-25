import Foundation
import SwiftUI

/// Links in the styles of buttons, and what is told of a view in a frame.
struct LinksScreen: View {
    @State private var opened = "nothing"
    @State private var width = 0
    private let page = URL(string: "https://example.org/terms")!

    private struct Boxed: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.padding(10).background(Color(red: 1, green: 0, blue: 0)).accessibilityLabel("boxed link")
        }
    }

    var body: some View {
        VStack(spacing: 20) {
            Text("links")
            Link("Plain", destination: page)
            Link("Bordered", destination: page).buttonStyle(.bordered)
            Link("Filled", destination: page).buttonStyle(.borderedProminent)
            Link(destination: page) { Text("Boxed") }.buttonStyle(Boxed())
            Link("Off", destination: page).buttonStyle(.bordered).disabled(true)
            Text("opened \(opened)")
            Color(red: 0, green: 0, blue: 1).frame(width: 120, height: 20)
                .onGeometryChange(for: Int.self) { Int($0.size.width.rounded()) } action: { width = $0 }
                .frame(width: 250, height: 40)
            Text("the view is \(width) wide")
        }
        .environment(\.openURL, OpenURLAction { url in
            opened = opened == "nothing" ? "once" : opened + " more"
            return .handled
        })
    }
}
