# TepWinUI (Windows 10/11 WinUI 3 Backend)

`TepWinUI` implements `TepCore.TepBackend` on Windows 10/11 using **WinUI 3** (Windows App SDK 1.8) with two complementary native hosting options:

1. **Windows App SDK WinUI 3 Host (`Sources/TepWinUI/WinUIHost`, CI-verified):**
   - Your Swift 6 app (`TepCore` + `TepAdaptive` + `TepWinUI`) compiles natively to a Windows DLL exporting the single-hop `tepui_winui_*` C-ABI (`include/tepui_winui.h`).
   - `TepWinUI.Host` turns the widget tree into authentic `Microsoft.UI.Xaml.Controls`, marshaled onto the UI thread's `DispatcherQueue`. It holds no app logic: state, layout decisions and events stay in Swift.
   - Supports unpackaged self-contained deployment (`WindowsPackageType=None`) and signed MSIX.

2. **Pure Swift via Curated `swift-winrt` Projections (No .NET Runtime):**
   - Generate targeted Swift 6 WinRT projections for the ~47 Windows App SDK types in [Tools/winui-projections/namespaces.json](../../Tools/winui-projections/namespaces.json):
     ```powershell
     ./Tools/winui-projections/generate-winrt.ps1 `
         -WindowsAppSDKPath "$env:USERPROFILE\.nuget\packages\microsoft.windowsappsdk\1.8.260921001" `
         -OutputDir "./Generated/TepWinUIProjections"
     ```
   - `WinUI3Backend.swift` routes directly to the generated `WinUI` module under `#if os(Windows) && canImport(WinUI)`.

## Status (December 2026)

The host renders the SwiftUI surface below. Each item is checked in a real WinUI 3 window by
`TepWinUI.Harness` (19 scenarios, run in CI), against the platform-neutral cases in
[docs/conformance](../../docs/conformance/README.md).

| SwiftUI | WinUI 3 | Cases |
| --- | --- | --- |
| `VStack` / `HStack` / `Spacer` / `.frame(maxWidth: .infinity)` | `TepStackLayoutPanel` (SwiftUI's flexible-length distribution and cross-axis alignment) | [layout](../../docs/conformance/layout.md) |
| `Grid` / `GridRow`, `LazyVGrid` / `LazyHGrid`, `Table` | `Grid` with shared columns, `TepLazyGridPanel` (flexible/adaptive/fixed tracks), table header + scrolling rows: selection, sorting, a row window that follows the scroll, arrow-key selection, column widths and a column menu (`columnCustomization:`) | [grids](../../docs/conformance/grids.md) |
| `.sheet`, `.alert`, `.confirmationDialog`, `.popover` | `ContentDialog`, `Flyout` | [presentations](../../docs/conformance/presentations.md) |
| `.searchable` | `AutoSuggestBox` above the content | [search](../../docs/conformance/search.md) |
| `NavigationSplitView`, `List(selection:)` + `NavigationLink(value:)` | `NavigationView` with a 240px left pane; sidebar titles in the pane header; selected rows highlighted | [split view](../../docs/conformance/split-view.md) |
| `NavigationStack`, `.navigationTitle` | Title row with a Back button; pushed screens fill the column | [navigation](../../docs/conformance/navigation.md) |
| `TabView` | `NavigationView`: a left sidebar from 720px wide, a top tab bar below (never a collapsed menu); `.tabBarOnly`/`.page` always top | [navigation](../../docs/conformance/navigation.md) (`tabs.adaptive`) |
| `.toolbar`, `ToolbarItem(placement:)` | Command row above the view: leading / principal / trailing by placement, plus a bottom bar | [toolbar](../../docs/conformance/toolbar.md) |
| Semantic colors and materials (`.primary`, `.secondary`, `.background`, `Material`, separators) | Fluent theme brushes (`theme:<BrushKey>`), re-resolved when the window switches between light and dark | [theme](../../docs/conformance/theme.md) |
| Menu commands (`.commands`, `CommandMenu`, `CommandGroup`) | `MenuBar` above the window content; items, toggles, submenus, shortcuts | [commands](../../docs/conformance/commands.md) |
| Styles (`.pickerStyle`, `.textFieldStyle`, `.listStyle`), `.tint`, `.badge`, `Image` sources and content modes | `SelectorBar` / `RadioButtons`, plain `TextBox`, inset list card, lightweight accent resources, `InfoBadge`, `Stretch` | [styles](../../docs/conformance/styles.md) |
| `withAnimation`, `.animation(_:value:)`, `.transition`, `.draggable`, `.dropDestination` | Storyboard opacity fades, implicit composition `Offset` animations, show and hide animations, `CanDrag` / `AllowDrop` with `DataPackage` | [animation](../../docs/conformance/animation.md) |
| `ContentUnavailableView` (incl. `.search`) | Centered symbol, title, description and actions | [content unavailable](../../docs/conformance/content-unavailable.md) |
| `.background`, `.cornerRadius`, `.border` on any view; padding order | Native `Background`/`CornerRadius`/`Padding`, or a wrapper `Border` for text, images and icons | [decorations](../../docs/conformance/decorations.md) |
| `Image(systemName:)`, `Label`, tab icons | `FontIcon` from bundled **Fluent UI System Icons** (378 SF Symbols, regular and filled; Segoe fallback) | [symbols](../../docs/conformance/symbols.md) |
| `Button` roles and styles, `Toggle`, `TextField`, `SecureField`, `Slider`, `Stepper`, `Picker`, `Menu`, `DisclosureGroup`, `Link`, `ProgressView` | `Button` (`AccentButtonStyle`, critical brush for `.destructive`), `ToggleSwitch` (label-leading row), `TextBox`, `PasswordBox`, `Slider`, `NumberBox`, `ComboBox`, `DropDownButton` + `MenuFlyout`, full-width `Expander`, `HyperlinkButton`, `ProgressRing`/`ProgressBar` | Showcase |

### Known gaps

Every gap from the December 2026 audit (`strata-637` in beads) is closed; new ones are filed
there.

By design for now: toolbar items get their own row rather than joining the navigation
title row; only one padding and one background per view are modeled; only opacity and
position changes animate (size and color changes jump); SF Symbols without a
table entry fall back to their base name (`trash.fill` → `trash`) or a placeholder. The
Windows 10 icon fallback (Segoe MDL2 Assets) has not been run on Windows 10.

## Fonts

The host bundles Fluent UI System Icons (MIT, `microsoft/fluentui-system-icons` at `b9d852d`)
in `WinUIHost/TepWinUI.Host/Assets/Fonts`, copied next to the app at build time; see
[docs/conformance/symbols.md](../../docs/conformance/symbols.md) to add symbols or update the
fonts. SF Symbols artwork is not bundled: TepUI maps names only.

## Testing

| Gate | What it covers |
| --- | --- |
| `swift test` | Reconciler, wire protocol and symbol table unit tests |
| `TepWinUI.Core.Tests` (xUnit) | The C# widget store |
| `TepWinUI.IntegrationTest` | The P/Invoke bridge, including worker-thread calls |
| `TepWinUI.Harness` | Live WinUI 3 windows: layout, brushes, glyphs and UI Automation round-trips; see [docs/conformance](../../docs/conformance/README.md#running-the-winui-3-harness) |

## Fluent Design Translation Highlights

- `.keyboardShortcut("s", modifiers: .command)` → Windows `KeyboardAccelerator` **`Ctrl+S`** (`VirtualKeyModifiers.Control`)
- `Button(role: .destructive)` → `SystemFillColorCriticalBrush` text (critical background for prominent buttons)
- `.foregroundStyle(.secondary)` / `.background(.background.secondary)` → `TextFillColorSecondaryBrush` / `SolidBackgroundFillColorSecondaryBrush`
- `WindowGroup` → `TepWinUIWindow` with `MicaBackdrop`
- `.font(.body.monospaced())` → `Cascadia Mono` / `Segoe UI Variable`
