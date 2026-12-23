#if !canImport(Darwin) // where Xcode makes these, but `swift build` does not
import SwiftUI

/// Uses what the TepResourceSymbols plugin generates.
struct SearchField: View {
    var body: some View {
        Text(.peaksCount(2)).foregroundStyle(.searchBox).background(Color.searchBox).tint(Color(.searchBox))
    }
}
#endif
