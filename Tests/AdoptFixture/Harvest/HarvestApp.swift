import SwiftUI

@main
struct HarvestApp: App {
    @State private var store = CropStore()

    var body: some Scene {
        WindowGroup {
            CropsPage().environment(store)
        }
    }
}
