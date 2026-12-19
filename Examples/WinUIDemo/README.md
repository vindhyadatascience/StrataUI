# StrataUI WinUI 3 showcase (Windows)

The Windows counterpart of [`Examples/AndroidDemo`](../AndroidDemo): a WinUI 3 app that runs
Swift's multi-screen `StrataShowcaseView` (tabs, navigation, live Dark Mode, `.task`, Fluent
controls, shapes, gradients, a PNG bitmap and `Canvas`) from `StrataApp.dll`. The C# side is
only [`Program.cs`](Program.cs): it names the Swift session export and opens a window.

## Run it

Requirements: the Swift 6.4 toolchain for Windows, the .NET 8 SDK, and Windows 10 1809 or later.
Nothing else needs installing: the app is unpackaged and bundles the Windows App SDK runtime.

```powershell
./Examples/WinUIDemo/stage-swift-libs.ps1
```

```powershell
dotnet run --project Examples/WinUIDemo/StrataWinUIDemo.csproj
```

`stage-swift-libs.ps1` builds `StrataApp.dll` and copies it, with the Swift runtime DLLs it
imports, into `native/win-<arch>/`; the build copies them next to the `.exe`, so the output
folder runs on a PC without Swift. Pass `-Configuration release` for an optimized build.

## Building your own Strata app for Windows

Derive from `StrataWinUIApplication` (in `StrataWinUI.Host`) as `DemoApp` does. It supplies the
WinUI control metadata and Fluent styles a code-only app needs, and loads `StrataApp.dll` on the
UI thread before any session is created. Keep this project's other pieces: `app.manifest`
(Windows 10/11 compatibility and PerMonitorV2 DPI), `DISABLE_XAML_GENERATED_MAIN`, and Windows
App SDK 1.8 or later (1.6 crashed during startup on about 1 in 4 launches in our testing).
