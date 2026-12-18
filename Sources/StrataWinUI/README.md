# StrataWinUI (WinUI 3 Backend)

`StrataWinUI` implements `StrataCore.DesktopBackend` on Windows 10/11 using **WinUI 3** (Windows App SDK) directly from Swift via curated [`swift-winrt`](https://github.com/thebrowsercompany/swift-winrt) language projections—no .NET runtime or WebView required.

## Generating Curated `swift-winrt` Projections

The Browser Company's archived `swift-winui` / `swift-windowsappsdk` snapshots explicitly recommend generating fresh projections with `swift-winrt`. StrataUI ships a curated namespace list ([Tools/winui-projections/namespaces.json](../../Tools/winui-projections/namespaces.json)) and PowerShell generator ([Tools/winui-projections/generate-winrt.ps1](../../Tools/winui-projections/generate-winrt.ps1)) that projects only the namespaces and WinUI 3 controls StrataUI actually wraps, keeping Swift-on-Windows compile times fast.

```powershell
# Run from a Developer PowerShell for VS 2022 with swift-winrt on PATH
./Tools/winui-projections/generate-winrt.ps1 `
    -WindowsAppSDKPath "$env:USERPROFILE\.nuget\packages\microsoft.windowsappsdk\1.6.250108002" `
    -OutputDir "./Generated/StrataWinUIProjections"
```

## Unpackaged Self-Contained Development

During local development and testing, use unpackaged self-contained Windows App SDK deployment (`WindowsPackageType=None`, `WindowsAppSDKSelfContained=true`) so executables run immediately without MSIX signing friction. Signed MSIX packaging can be layered on for Microsoft Store or enterprise distribution.

## Native Control Mapping Highlights

- `NavigationSplitView` → `Microsoft.UI.Xaml.Controls.NavigationView` (`PaneDisplayMode.Auto`)
- `.toolbar` → `CommandBar` + TitleBar content
- `.commands` → `MenuBar` / `MenuBarItem` / `MenuFlyoutItem`
- `.keyboardShortcut` → `KeyboardAccelerator`
- `.sheet` / `.alert` → `ContentDialog`
- `Image(systemName:)` → `FontIcon` (Segoe Fluent Icons via `SemanticSymbol`)
