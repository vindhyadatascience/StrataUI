// Non-Apple SwiftUI drop-in shim:
// On Linux, Windows, and Android, this module lets unmodified `import SwiftUI`
// source files compile directly against TepUI (TepCore + TepAdaptive + native backend).
// On Apple platforms, this target is omitted so `import SwiftUI` resolves directly to Apple's SwiftUI.

@_exported import TepUI
