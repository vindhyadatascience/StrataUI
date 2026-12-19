import StrataCore
import StrataWinUI
import StrataAndroid

/// Interactive SwiftUI view mounted inside the live `StrataApp` dynamic library
/// to verify end-to-end native integration across:
/// - Windows 10/11: C# `StrataWinUINativeBridge` (P/Invoke) <-> `StrataApp.dll`
/// - Linux/Android: C `strata_jni.c` (JNI) <-> `libStrataApp.so`
public struct StrataIntegrationDemoView: View {
    @State private var count = 0
    @State private var query = ""
    @State private var selectedTheme = 0

    public init() {}

    public var body: some View {
        VStack(spacing: 12) {
            Text("Count: \(count)")
                .font(.title2)
            Button("Increment") {
                count += 1
            }
            TextField("Search", text: $query)
            Picker("Theme", selection: $selectedTheme) {
                Text("Light").tag(0)
                Text("Dark").tag(1)
                Text("System").tag(2)
            }
            ProgressView(value: Double(count), total: 10.0)
        }
        .padding(16)
    }
}

/// Creates a live WinUI 3 session hosting `StrataIntegrationDemoView` and returns its session ID.
@_cdecl("strata_demo_create_winui_session")
public func strata_demo_create_winui_session() -> UInt64 {
    // Returns 0 if called off the thread that owns Strata's UI state.
    StrataUIThread.withUIThread {
        StrataWinUISessionRegistry.shared.createSession {
            StrataIntegrationDemoView()
        }
    } ?? 0
}

/// Creates a live Android Compose session hosting `StrataIntegrationDemoView` and returns its session ID.
@_cdecl("strata_demo_create_android_session")
public func strata_demo_create_android_session() -> UInt64 {
    // Returns 0 if called off the thread that owns Strata's UI state.
    StrataUIThread.withUIThread {
        StrataAndroidSessionRegistry.shared.createSession {
            StrataIntegrationDemoView()
        }
    } ?? 0
}

/// Layout and gesture coverage for the live WinUI 3 harness: stack alignment, ZStack overlay,
/// onTapGesture, and Menu, which previously fell back to an empty Grid on Windows.
public struct StrataLayoutDemoView: View {
    @State private var taps = 0

    public init() {}

    public var body: some View {
        VStack(spacing: 16) {
            Text("Centered title")
            VStack(alignment: .leading, spacing: 4) {
                Text("Leading short")
                Text("Leading aligned, noticeably longer line")
            }
            HStack(alignment: .top, spacing: 8) {
                Text("Top")
                Text("Two\nlines")
            }
            ZStack(alignment: .bottomTrailing) {
                Text("Back layer text")
                Text("Front")
            }
            Text("Taps: \(taps)")
                .onTapGesture { taps += 1 }
            Menu("Actions") {
                Button("Add 10") { taps += 10 }
                Button("Reset") { taps = 0 }
            }
        }
        .padding(16)
    }
}

/// Creates a live WinUI 3 session hosting `StrataLayoutDemoView` and returns its session ID.
@_cdecl("strata_demo_create_winui_layout_session")
public func strata_demo_create_winui_layout_session() -> UInt64 {
    // Returns 0 if called off the thread that owns Strata's UI state.
    StrataUIThread.withUIThread {
        StrataWinUISessionRegistry.shared.createSession {
            StrataLayoutDemoView()
        }
    } ?? 0
}
