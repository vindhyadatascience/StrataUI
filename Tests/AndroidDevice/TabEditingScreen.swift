import SwiftUI
#if !os(iOS) && !os(macOS)
import TepCore

/// Tabs in a sidebar that people can hide and move. The screen has to be wide.
struct TabEditingScreen: View {
    @State private var customization = TabViewCustomization()

    var body: some View {
        TabView {
            TabSection("Shelves") {
                Tab("Apples", systemImage: "star") { Text("order \(order)") }.customizationID("apples")
                Tab("Bread", systemImage: "heart") { Text("bread page") }.customizationID("bread")
                Tab("Corn", systemImage: "leaf") { Text("corn page") }.customizationID("corn")
            }
            .customizationID("shelves")
        }
        .tabViewStyle(.sidebarAdaptable)
        .defaultAdaptableTabBarPlacement(.sidebar)
        .tabViewCustomization($customization)
    }

    private var order: String { customization[section: "shelves"].tabOrder?.joined(separator: " ") ?? "unchanged" }
}
#endif
