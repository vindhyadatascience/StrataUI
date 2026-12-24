#if os(Android)
import TepCore
import TepAndroid
import GPUDemoUI

@_cdecl("tepui_app_create_android_session")
public func tepui_app_create_android_session() -> UInt64 {
    TepUIThread.withUIThread {
        TepAndroidSessionRegistry.shared.createAppSession(GPUDemoApp())
    } ?? 0
}
#elseif os(Windows)
import TepCore
import TepWinUI
import GPUDemoUI

@_cdecl("tepui_app_create_winui_session")
public func tepui_app_create_winui_session() -> UInt64 {
    TepUIThread.withUIThread {
        TepWinUISessionRegistry.shared.createAppSession(GPUDemoApp())
    } ?? 0
}
#else
public enum GPUDemoBridgeInfo {
    public static let bundleID = "com.example.gpu-demo"
}
#endif