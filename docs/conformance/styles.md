# Control styles, tint, badges and images (`styles.*`)

Platform-neutral cases using `StrataStylesDemoView` (`Examples/StrataNativeDemo`). The view
uses `Image("strata-sample")`, which loads `Assets/strata-sample.png` next to the app. The WinUI
harness generates that image: 160×80, red left half, blue right half.

| Case | SwiftUI source | Expectation | WinUI 3 | Android |
| --- | --- | --- | --- | --- |
| `styles.picker-segmented` | `Picker(…).pickerStyle(.segmented)` | One row of mutually exclusive segments; choosing one updates the binding. | harness `styles` (`SelectorBar`) | not run |
| `styles.picker-inline` | `Picker("Flavor", …).pickerStyle(.inline)` | Every option is shown under the label, with the selected one marked; choosing one updates the binding. | harness `styles` (`RadioButtons`) | not run |
| `styles.textfield` | `.textFieldStyle(.plain)`, `.textFieldStyle(.roundedBorder)` | A plain field has no box or border; a rounded-border field keeps its box. | harness `styles` | not run |
| `styles.tint` | `Toggle(…).tint(.orange)` | The control's accent (the switch's on track) is the tint color. | harness `styles` (lightweight accent resources) | not run |
| `styles.list-inset` | `List { … }.listStyle(.inset)` | Rows sit on a rounded card inset from the edges. | harness `styles` | not run |
| `styles.badge` | `Text("Inbox").badge(3)` in a List; `.tabItem { … }.badge(2)` | The row shows a 3 at its trailing edge, and the tab shows a 2. | harness `styles` (`InfoBadge`) | not run |
| `styles.image-mode` | `Image("strata-sample").resizable().aspectRatio(contentMode: .fit / .fill).frame(width: 80, height: 60)` | Named images load. With `.fit` the whole image fits inside the frame; with `.fill` it covers the frame, and without `.clipped()` it overflows. | harness `styles` (`Stretch.Uniform` / `UniformToFill`) | not run |

Entry points: `strata_demo_create_winui_styles_session`, `strata_demo_create_android_styles_session`.

WinUI notes:
- `.pickerStyle(.menu)` / `automatic` stays a `ComboBox`.
- `.listStyle(.sidebar)` uses compact rows on the pane background; `plain` / `automatic` rows are flush with the edges.
- `.tint` sets the Fluent lightweight-styling accent keys (switch, slider, check box, radio, accent button, hyperlink, progress) on the view, so the controls inside it use the tint too.
- A non-numeric `.badge("New")` shows as a dot, because `InfoBadge` can't display text.
- `Image(_ name:)` looks for `Assets/<name>` with an image extension next to the app. `Image(filePath:)` and URL images load from that location.
