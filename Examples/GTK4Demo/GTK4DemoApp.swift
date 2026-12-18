#if os(Linux)
import DropInSwiftUISample
import StrataGTK

/// Launches the unmodified `import SwiftUI` `DropInSampleView` inside a real
/// GNOME / GTK4 + libadwaita desktop window (`AdwApplicationWindow`).
///
/// Run on Linux with:
/// ```bash
/// swift run GTK4Demo
/// ```
@main
@MainActor
struct GTK4DemoMain {
    static func main() {
        let host = GTK4AppHost(
            applicationID: "org.strataui.Demo",
            title: "StrataUI Drop-In SwiftUI Demo",
            defaultWidth: 1024,
            defaultHeight: 700
        )
        _ = host.run {
            DropInSampleView()
        }
    }
}
#endif
