import SwiftUI
#if !os(iOS) && !os(macOS)
import TepCore

/// Round symbols that change in place while `isActive`.
struct SymbolEffectsScreen: View {
    @State private var isActive = false
    @State private var count = 0

    var body: some View {
        VStack(spacing: 4) {
            Button(isActive ? "Effects end" : "Effects start") { isActive.toggle(); count += 1 }
            dot("grows").symbolEffect(.scale.up, isActive: isActive)
            dot("hides").symbolEffect(.disappear, isActive: isActive)
            dot("turns").symbolEffect(.rotate, value: count)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white)
    }

    private func dot(_ name: String) -> some View {
        Image(systemName: "circle.fill").font(.system(size: 80)).foregroundStyle(Color(red: 1, green: 0, blue: 0))
            .frame(width: 160, height: 160).accessibilityLabel(name)
    }
}
#endif
