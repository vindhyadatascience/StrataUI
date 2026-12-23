#if os(macOS) || os(iOS) || os(Linux)
import SwiftUI
import GPUDemoUI

@main
struct GPUDemoLauncher {
    @MainActor static func main() {
        GPUDemoApp.main()
    }
}
#else
import Foundation
import GPUDemoUI

@main
struct GPUDemoLauncher {
    static func main() {
        print("GPUDemo runs from its host app here, which loads the GPUDemoBridge library.")
    }
}
#endif