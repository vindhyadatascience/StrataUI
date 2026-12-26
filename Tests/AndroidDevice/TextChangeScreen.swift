import SwiftUI
#if !os(iOS) && !os(macOS)
import TepCore

/// Numbers that give way to others with a content transition.
struct TextChangeScreen: View {
    @State private var number = 8888

    var body: some View {
        VStack(spacing: 8) {
            Button("Change them") { withAnimation(.linear(duration: 60)) { number = 8811 } }
            Button("End") { number = 88 }
            shown("fading").contentTransition(.opacity)
            shown("rolling").contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white)
    }

    private func shown(_ name: String) -> some View {
        Text(verbatim: "\(number)").font(.system(size: 60)).foregroundStyle(Color(red: 1, green: 0, blue: 0))
            .frame(width: 280, height: 120).accessibilityLabel(name)
    }
}
#endif
