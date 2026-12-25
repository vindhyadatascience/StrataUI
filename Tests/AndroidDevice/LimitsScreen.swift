import Foundation
import SwiftUI

/// Views in frames with a greatest size, each in a room 300 points wide, and where they are in it.
struct LimitsScreen: View {
    @State private var places: [String: CGRect] = [:]
    private var red: Color { Color(red: 1, green: 0, blue: 0) }
    private var wide: some View { red.frame(maxWidth: .infinity, minHeight: 10, maxHeight: 10) }

    private struct Row: Layout {
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { CGSize(width: subviews.count * 60, height: 20) }
        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            for (index, subview) in subviews.enumerated() {
                subview.place(at: CGPoint(x: bounds.minX + CGFloat(index) * 60, y: bounds.minY), proposal: ProposedViewSize(width: 40, height: 20))
            }
        }
    }

    private struct Beds: View {
        var body: some View {
            Color(red: 0, green: 0, blue: 1).frame(width: 40, height: 20)
            Color(red: 0, green: 1, blue: 0).frame(width: 40, height: 20)
        }
    }

    private func tell(_ name: String, _ view: some View) -> some View {
        view.onGeometryChange(for: CGRect.self) { $0.frame(in: .named("room")) } action: { places[name] = $0 }
    }

    private func room(_ view: some View) -> some View {
        VStack(spacing: 0) { view }.frame(width: 300, height: 24).coordinateSpace(name: "room")
    }

    var body: some View {
        VStack(spacing: 2) {
            room(tell("wide", VStack { wide }.frame(maxWidth: 150)))
            room(tell("narrow", VStack { Text("a") }.frame(maxWidth: 150)))
            room(VStack { tell("leading", Text("a")) }.frame(maxWidth: 150, alignment: .leading))
            room(tell("text", Text("a").frame(maxWidth: 150)))
            room(HStack(spacing: 0) { tell("one", wide.frame(maxWidth: 100)); tell("two", wide) })
            room(HStack(spacing: 0) { tell("three", wide.frame(maxWidth: 200)); tell("four", wide.frame(maxWidth: 200)) })
            room(VStack { tell("small", wide.frame(maxWidth: 150)) }.frame(width: 100))
            room(ScrollView { tell("scrolled", Text("body")) })
            room(ScrollView { tell("scrolled frame", VStack { wide }.frame(maxWidth: 150)) })
            room(HStack { Text("a"); ProgressView(value: 0.5) }).overlay { EmptyView() }
            room(ScrollView { tell("bar", HStack { Text("a"); ProgressView(value: 0.5) }) })
            Row { Beds() }.background(red).accessibilityElement().accessibilityLabel("several")
            ForEach(places.keys.sorted(), id: \.self) { name in
                Text("\(name): \(Int((places[name]?.minX ?? 0).rounded())) \(Int((places[name]?.width ?? 0).rounded()))").font(.caption2)
            }
            Text("limits")
        }
    }
}
