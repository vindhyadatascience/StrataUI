# SF Symbols (`symbols.*`)

`Image(systemName:)`, `Label(_:systemImage:)` and tab icons resolve SF Symbol names through
`SemanticSymbol` (`Sources/StrataCore/Symbols/SemanticSymbol.swift`): 240 common symbols, each with
a Fluent UI System Icons glyph, a Segoe Fluent Icons glyph, a Freedesktop symbolic icon and a
Material icon name. A variant without its own entry resolves to its base symbol (`trash.fill` →
`trash`, `bell.badge` → `bell`); `.fill` selects the filled form where the platform has one.

| Case | Expectation | WinUI 3 | Android |
| --- | --- | --- | --- |
| `symbols.gallery` | `StrataSymbolGalleryDemoView`: every mapped symbol draws a real icon, never the placeholder. | harness `symbols` | verified on device (all 218 Material names mapped; `help_outline` fallback) |
| `symbols.fill` | `.fill` symbols draw the filled form. | harness `symbols` | verified (`heart.fill`, `star.fill`, `circle.fill`, `bookmark.fill`) |

Entry points: `strata_demo_create_winui_symbols_session`, `strata_demo_create_android_symbols_session`.

## WinUI fonts

StrataWinUI.Host bundles **Fluent UI System Icons** (MIT, `microsoft/fluentui-system-icons` at
`b9d852d`): `Assets/Fonts/FluentSystemIcons-{Regular,Filled}.ttf` and its license, copied to the
app's output. Icons use the 20px glyphs. Without the fonts, the host falls back to Segoe Fluent
Icons (Windows 11) / Segoe MDL2 Assets (Windows 10).

To map a new symbol, find the icon in `Tools/symbols/FluentSystemIcons-*.json` (name → codepoint
at the bundled revision) and add an `entry` to `SemanticSymbol.table`; check the glyph by
rendering it. When updating the fonts, update the JSON maps from the same revision and regenerate
the codepoints. SF Symbols artwork is Apple's and only licensed for Apple platforms: Strata maps
names only.
