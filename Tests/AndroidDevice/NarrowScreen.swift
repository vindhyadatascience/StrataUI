import SwiftUI

/// Fields with a placeholder that is too long, and a row whose spacer gets what is left. The page ignores no edge.
struct NarrowScreen: View {
    @State private var text = ""

    var body: some View {
        VStack(spacing: 12) {
            Text("at the top").frame(maxWidth: .infinity).background(Color.yellow)
            HStack(spacing: 8) {
                Label("Train", systemImage: "book").lineLimit(1)
                Spacer(minLength: 8)
                Button("More") {}
            }
            .background(Color.green).named("row")
            Group {
                TextField("Name", text: $text).named("short field")
                TextField("Search by player, opening or event", text: $text).named("long field")
                TextField("Name", text: $text).textFieldStyle(.plain).named("short plain")
                TextField("Search by player, opening or event", text: $text).textFieldStyle(.plain).named("long plain")
                SecureField("Name", text: $text).named("short secret")
                SecureField("Search by player, opening or event", text: $text).named("long secret")
            }
            .frame(width: 180)
            Spacer()
        }
        .ignoresSafeArea(.container, edges: [])
    }
}
