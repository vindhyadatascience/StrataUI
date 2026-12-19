# StrataWinUI (Windows 10/11 WinUI 3 Backend)

`StrataWinUI` implements `StrataCore.StrataBackend` on Windows 10/11 using **WinUI 3** (Windows App SDK) with two complementary native hosting options:

1. **Windows App SDK WinUI 3 Host (`Sources/StrataWinUI/WinUIHost` — CI-verified today):**
   - Your Swift 6 app (`StrataCore` + `StrataAdaptive` + `StrataWinUI`) compiles natively to a Windows DLL exporting the single-hop `strata_winui_*` C-ABI (`include/strata_winui.h`).
   - `StrataWinUI.Host` renders authentic `Microsoft.UI.Xaml.Controls` (`NavigationView`, `TextBlock`, `Button` with `AccentButtonStyle` & `KeyboardAccelerator`, `ToggleSwitch`, `TextBox`, `PasswordBox`, `Slider`, `NumberBox`, `Expander`, `FontIcon` Segoe Fluent Icons, `MicaBackdrop`) marshaled onto `DispatcherQueue`.
   - Zero engine logic in C#; supports unpackaged self-contained deployment (`WindowsPackageType=None`) and signed MSIX.

2. **Pure Swift via Curated `swift-winrt` Projections (No .NET Runtime):**
   - Generate targeted Swift 6 WinRT projections for the ~47 Windows App SDK types in [Tools/winui-projections/namespaces.json](../../Tools/winui-projections/namespaces.json):
     ```powershell
     ./Tools/winui-projections/generate-winrt.ps1 `
         -WindowsAppSDKPath "$env:USERPROFILE\.nuget\packages\microsoft.windowsappsdk\1.8.260921001" `
         -OutputDir "./Generated/StrataWinUIProjections"
     ```
   - `WinUI3Backend.swift` routes directly to the generated `WinUI` module under `#if os(Windows) && canImport(WinUI)`.

## Fluent Design Translation Highlights

- `.keyboardShortcut("s", modifiers: .command)` → Windows `KeyboardAccelerator` **`Ctrl+S`** (`VirtualKeyModifiers.Control`)
- `Image(systemName:)` → `FontIcon` (`Segoe Fluent Icons` via `SemanticSymbol`)
- `NavigationSplitView` → `NavigationView` (`PaneDisplayMode.Auto`)
- `WindowGroup` → `StrataWinUIWindow` with `MicaBackdrop`
- `.font(.body.monospaced())` → `Cascadia Mono` / `Segoe UI Variable`
