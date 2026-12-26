# SF Symbols (`symbols.*`)

`Image(systemName:)`, `Label(_:systemImage:)` and tab icons resolve SF Symbol names through
`SemanticSymbol` (`Sources/TepCore/Symbols/SemanticSymbol.swift`): 823 common symbols, each with
a Fluent UI System Icons glyph, a Segoe Fluent Icons glyph, a Freedesktop symbolic icon and a
Material icon name. A variant without its own entry resolves to its base symbol (`trash.fill` →
`trash`, `bell.badge` → `bell`); `.fill` selects the filled form where the platform has one.

| Case | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- |
| `symbols.gallery` | `TepSymbolGalleryDemoView`: every mapped symbol draws a real icon, never the placeholder. | harness `symbols` | harness `symbols` (Freedesktop symbolic icon theme) | verified on device (all 544 Material names mapped; `help_outline` fallback) |
| `symbols.size` | A symbol with no `.font` is sized to go with body text. | harness `styles` (16, beside 14-point text) | platform default | platform default |
| `symbols.fill` | `.fill` symbols draw the filled form. | harness `symbols` | harness `symbols` (Freedesktop icon lookup) | verified (`heart.fill`, `star.fill`, `circle.fill`, `bookmark.fill`) |
| `symbols.in-text` | `Text(Image(systemName:)) + Text(" words")`: the symbol is drawn in the line, in its own color and at the size of its text, and only the words are read out. An image by name, path or data stands on the baseline in its own size. | harness `styledtext` (`Run` in an icon font), `textpictures` | drawn, not checked by the harness | drawn, not checked by the harness |
| `symbols.effects` | `.symbolEffect` bounces, pulses, wiggles, turns, breathes, scales or hides the symbols inside, with the times and amounts measured of SwiftUI on macOS 27.3. Only `Image` moves, not the icon of a `Label`. The whole symbol moves at once, as there are no layers. With reduced motion only scaling and hiding are left, without movement. | shared tests `SymbolEffectTests`; not seen on Windows | shared tests `SymbolEffectTests` | device screen `symbolEffects` |
| `symbols.replace` | With `.contentTransition(.symbolEffect(.replace))` the old symbol shrinks before the new one grows, also without an animation; `upUp` and `offUp` differ as in SwiftUI. | shared tests `SymbolEffectTests`; not seen on Windows | shared tests `SymbolEffectTests` | shared tests `SymbolEffectTests` |
| `text.change` | Under an animation, `.contentTransition(.opacity)` fades a text into the next one, and `.interpolate` keeps what both begin with. With `.numericText` the digits that differ roll one after the other, 0.3 s each however long the animation is, and the equal end of the number slides. Times are measured of SwiftUI on macOS 27.3; its blur is left out. Without a `.contentTransition` a text changes at once, where SwiftUI interpolates. | shared tests `TextChangeTests`; not seen on Windows | tests `TextChangeTests`, `GTK4LiveTextChangeTests` | device screen `textChange` |

Entry points: `tepui_demo_create_winui_symbols_session`, `tepui_demo_create_android_symbols_session`.

## WinUI fonts

TepWinUI.Host bundles **Fluent UI System Icons** (MIT, `microsoft/fluentui-system-icons` at
`b9d852d`): `Assets/Fonts/FluentSystemIcons-{Regular,Filled}.ttf` and its license, copied to the
app's output. Icons use the 20px glyphs. Without the fonts, the host falls back to Segoe Fluent
Icons (Windows 11) / Segoe MDL2 Assets (Windows 10).

To map a new symbol, find the icon in `Tools/symbols/FluentSystemIcons-*.json` (name → codepoint
at the bundled revision) and add an `entry` to `SemanticSymbol.table`; check the glyph by
rendering it. When updating the fonts, update the JSON maps from the same revision and regenerate
the codepoints. SF Symbols artwork is Apple's and only licensed for Apple platforms: Tep maps
names only.
