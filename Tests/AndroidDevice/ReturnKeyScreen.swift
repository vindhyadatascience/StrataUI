import SwiftUI

/// What Return does in fields: it ends the focus, goes on to the next field, or stays, as the app says in onSubmit.
struct ReturnKeyScreen: View {
    private enum Field { case plain, name, town, chat }
    @State private var texts = ["", "", "", ""]
    @State private var sent = 0
    @FocusState private var field: Field?

    var body: some View {
        VStack(spacing: 16) {
            Text("in \(field.map { "\($0)" } ?? "none"), sent \(sent)")
            TextField("Plain", text: $texts[0]).focused($field, equals: .plain)
            TextField("Name", text: $texts[1]).focused($field, equals: .name).submitLabel(.next).onSubmit { field = .town }
            TextField("Town", text: $texts[2]).focused($field, equals: .town)
            TextField("Chat", text: $texts[3]).focused($field, equals: .chat).onSubmit { sent += 1; texts[3] = ""; field = .chat }
        }
    }
}
