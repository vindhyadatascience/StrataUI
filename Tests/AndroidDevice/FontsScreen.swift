import SwiftUI

/// Texts whose places tell how wide their letters are.
struct FontsScreen: View {
    private let word = "Hamburgefonts "

    var body: some View {
        VStack(alignment: .leading) {
            Group {
                Text(word + "s")
                Text(word + "c").fontWidth(.condensed)
                Text(word + "p").fontWidth(.compressed)
                Text(word + "e").fontWidth(.expanded)
                Text(word + "f").fontDesign(.serif)
                Text("\(Text(word).fontWidth(.condensed))r")
            }
            .font(.system(size: 24)).fixedSize()
            Canvas { context, _ in
                context.draw(Text(word + "x").font(.system(size: 24)).fontWidth(.condensed), at: .zero, anchor: .topLeading)
            }
            .frame(width: 250, height: 40)
        }
    }
}
