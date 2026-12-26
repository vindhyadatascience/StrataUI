import SwiftUI

/// Colors behind views with a size of their own, in larger frames, and sizes that are reported.
struct BoxesScreen: View {
    @State private var size = CGSize.zero
    @State private var framed = CGSize.zero

    private func box(_ name: String, _ view: some View) -> some View {
        ZStack { view }.accessibilityElement(children: .ignore).accessibilityLabel(name)
    }

    var body: some View {
        VStack(spacing: 8) {
            Text("boxes")
            box("ownHeight", Color.clear.frame(height: 40).background(Color.red).frame(width: 200, height: 80))
            box("ownSize", Color.clear.frame(width: 100, height: 40).background(Color.red).frame(width: 200, height: 80))
            box("stack", VStack { Text(" ") }.background(Color.red).frame(width: 200, height: 80))
            box("spread", HStack { Text(" "); Spacer() }.background(Color.red).frame(width: 200, height: 80))
            Color.blue.onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }.frame(width: 200, height: 40)
            Text("is \(Int(size.width)) by \(Int(size.height))")
            Color.clear.onGeometryChange(for: CGSize.self) { $0.size } action: { framed = $0 }
                .frame(height: 40).background(Color.green).frame(width: 200, height: 80)
            Text("has \(Int(framed.width)) by \(Int(framed.height))")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.white)
    }
}
