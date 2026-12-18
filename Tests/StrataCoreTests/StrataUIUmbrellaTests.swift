import StrataUI
import Testing

@Suite("StrataUI Platform Umbrella")
@MainActor
struct StrataUIUmbrellaTests {

    @Test("StrataUI identifies the active native platform")
    func platformIdentification() {
        #if canImport(SwiftUI) && !STRATA_FORCE_DESKTOP
        #expect(StrataPlatform.current == .apple)
        #elseif os(Windows)
        #expect(StrataPlatform.current == .windowsWinUI3)
        #elseif os(Linux)
        #expect(StrataPlatform.current == .linuxGTK4Adwaita)
        #else
        #expect(StrataPlatform.current == .desktopHeadless)
        #endif
    }

    @Test("Shared AdaptiveShell compiles cleanly against StrataUI on every platform")
    func adaptiveShellCompilesAgainstUmbrella() {
        enum Section: String, Hashable, Sendable {
            case home
            case settings
        }

        struct SampleAppView: View {
            @State private var selection: Section = .home

            var body: some View {
                AdaptiveShell(
                    title: "StrataUI",
                    destinations: [
                        .init(id: Section.home, title: "Home", systemImage: "house"),
                        .init(id: Section.settings, title: "Settings", systemImage: "gear"),
                    ],
                    selection: $selection
                ) { section in
                    Text("Section: \(section.rawValue)")
                }
            }
        }

        let view = SampleAppView()
        #expect(String(describing: type(of: view)) == "SampleAppView")
    }
}
