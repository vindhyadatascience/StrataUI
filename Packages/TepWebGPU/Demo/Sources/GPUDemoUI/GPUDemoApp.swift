import SwiftUI

/// The app on every platform. The GPUDemo target starts it on macOS, iOS and Linux, and
/// GPUDemoBridge on Android and Windows.
public struct GPUDemoApp: App {
    public init() {}

    public var body: some Scene {
        WindowGroup("GPUDemo") {
            ContentView()
        }
    }
}