import SwiftUI

/// Labels in a phone's bar, a sheet with a bar of its own, and rows of fixed size.
struct PhoneBarsScreen: View {
    @State private var isPresented = false
    @State private var last = "nothing"

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("did \(last)")
                Button("Open sheet") { isPresented = true }
                HStack(spacing: 6) {
                    Circle().frame(width: 10, height: 10)
                    Text("White")
                    Text("0 moves")
                }
                .lineLimit(1).fixedSize()
                HStack {
                    ForEach([1, 3], id: \.self) { lines in
                        VStack {
                            ForEach(0..<lines, id: \.self) { Text("line \($0) of \(lines)") }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .background(Color.yellow)
                        .named("card \(lines)")
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                HStack { Button("Outlined") { last = "outlined" } }
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.1), lineWidth: 0.5))
                HStack { Button("Dashed") { last = "dashed" } }
                    .overlay(Capsule().stroke(Color.red, style: StrokeStyle(lineWidth: 1, dash: [3])))
                HStack { Button("Measured") { last = "measured" } }
                    .overlay(GeometryReader { _ in Color.clear })
                Divider()
                Text("below the line").foregroundStyle(.red)
                Spacer()
            }
            .navigationTitle("Bars")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { last = "paste" } label: { Label("Paste game", systemImage: "doc.on.clipboard") }
                    } label: {
                        Label("Import", systemImage: "square.and.arrow.down")
                    }
                }
                ToolbarItem(placement: .primaryAction) { Button("Add", systemImage: "plus") { last = "add" } }
                ToolbarItem(placement: .primaryAction) {
                    Button { last = "words" } label: { Label("Words", systemImage: "star").labelStyle(.titleAndIcon) }
                }
            }
        }
        .sheet(isPresented: $isPresented) {
            NavigationStack {
                ScrollView {
                    VStack {
                        Text("first in the sheet")
                        ForEach(0..<30) { Text("row \($0)") }
                    }
                }
                .navigationTitle("Setup")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { isPresented = false } } }
                .safeAreaInset(edge: .bottom) { Text("at the bottom") }
            }
        }
    }
}
