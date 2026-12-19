# Conformance cases

Platform-neutral evaluation cases for StrataUI backends. Each case names a SwiftUI behavior and
states what SwiftUI renders; every backend is scored against that same expectation. Each area
has a demo view in [Examples/StrataNativeDemo/StrataNativeDemo.swift](../../Examples/StrataNativeDemo/StrataNativeDemo.swift)
with a `strata_demo_create_winui_<name>_session` and `strata_demo_create_android_<name>_session`
entry point, so the same view runs on every target.

## Areas

| Area | Cases | Demo view | WinUI 3 harness scenario |
| --- | --- | --- | --- |
| [Stack layout](layout.md) | `layout.*` (Spacer, flexible views, compression) | `StrataSpacerDemoView` (`StrataLayoutDemoView` for `layout`) | `spacer`, `layout` |
| [Grids & tables](grids.md) | `grid.*` (Grid, lazy grids, Table) | `StrataGridDemoView` | `grid` |
| [Presentations](presentations.md) | `present.*` (`.sheet`, `.alert`, `.confirmationDialog`, `.popover`) | `StrataPresentationDemoView` | `presentation` |
| [Search](search.md) | `search.*` (`.searchable`) | `StrataSearchDemoView` | `search` |
| [Split view](split-view.md) | `split.*` (`NavigationSplitView`, list selection) | `StrataSplitViewDemoView` | `split` |
| [Navigation](navigation.md) | `nav.*`, `tabs.adaptive` | `StrataNavigationDemoView`, `StrataShowcaseView` | `navigation`, `showcase` |
| [Toolbars](toolbar.md) | `toolbar.*` (`ToolbarItemPlacement`) | `StrataToolbarDemoView` | `toolbar` |
| [Theme](theme.md) | `theme.*` (semantic colors in light/dark) | `StrataThemeDemoView` | `theme` |
| [Content unavailable](content-unavailable.md) | `unavailable.*` | `StrataContentUnavailableDemoView` | `unavailable` |
| [Backgrounds & corners](decorations.md) | `decor.*` | `StrataDecorationDemoView` | `decor` |
| [SF Symbols](symbols.md) | `symbols.*` | `StrataSymbolGalleryDemoView` | `symbols` |
| [Accessibility](accessibility.md) | `a11y.*` (`.accessibilityValue`, `.accessibilityHidden`) | `StrataAccessibilityDemoView` | `a11y` |
| [Menu commands](commands.md) | `commands.*` (`.commands`, `CommandMenu`, `CommandGroup`) | `StrataCommandsDemoApp` | `commands` |
| [Styles, tint, badges, images](styles.md) | `styles.*` (`.pickerStyle`, `.textFieldStyle`, `.listStyle`, `.tint`, `.badge`, `Image` modes) | `StrataStylesDemoView` | `styles` |

The Showcase (`showcase`) and the counter demo (`demo`) are broader smoke scenarios.

## Running the WinUI 3 harness

`StrataWinUI.Harness` opens one scenario in a real WinUI 3 window, checks the native element
tree (positions, sizes, brushes, glyphs) and drives it through UI Automation, then writes a
screenshot and a visual-tree dump. CI runs every scenario on each push.

```powershell
swift build
dotnet build Sources/StrataWinUI/WinUIHost/StrataWinUI.Harness/StrataWinUI.Harness.csproj -p:Platform=x64
$env:PATH = "$(swift build --show-bin-path);$env:PATH"   # StrataApp.dll
$exe = Get-ChildItem Sources/StrataWinUI/WinUIHost/StrataWinUI.Harness/bin -Recurse -Filter StrataWinUI.Harness.exe | Select-Object -First 1
& $exe.FullName --scenario toolbar --out harness-out    # add --interactive to keep the window open
```

The exit code is non-zero when a check fails; `harness-out/<scenario>.log` lists each failure by
case name.

## Android

Android runs of these cases (phone, tablet, desktop form factors) are tracked by the macOS
session; the case tables mark them "not run" until a result is recorded.
