import Foundation
import Testing
@testable import TepCore

private struct SizedApp: App {
    var body: some Scene {
        Window("Help", id: "help") { Text("Help") }.defaultSize(width: 300, height: 200)
        WindowGroup { Text("Main") }.defaultSize(width: 1000, height: 700).environment(\.colorScheme, .dark)
        Settings { Text("Settings") }.defaultSize(width: 400, height: 300)
    }
}

private struct PlainApp: App {
    var body: some Scene { WindowGroup { Text("Main") } }
}

@Suite("Main window size") @MainActor
struct MainWindowSizeTests {
    @Test("The main window's size is its scene's, not another window's")
    func size() {
        #expect(TepAppLauncher.primaryWindowSize(of: SizedApp()) == CGSize(width: 1000, height: 700))
        #expect(TepAppLauncher.primaryWindowSize(of: PlainApp()) == nil)
    }
}
