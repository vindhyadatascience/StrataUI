# Control styles, tint, badges and images (`styles.*`)

Platform-neutral cases using `TepStylesDemoView` (`Examples/TepNativeDemo`). The view
uses `Image("tepui-sample")`, which loads `Assets/tepui-sample.png` next to the app. The WinUI
harness generates that image: 160×80, red left half, blue right half.

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `styles.background.moves` | `Text(…).background(…)` with `.offset`, `.scaleEffect`, `.opacity`, or placed by a custom `Layout` | The background moves, grows and fades with its text. | harness `moved` | not checked | not checked |
| `styles.picker-segmented` | `Picker(…).pickerStyle(.segmented)` | One row of mutually exclusive segments; choosing one updates the binding. | harness `styles` (`SelectorBar`) | harness `styles` (`GtkBox.linked` `GtkToggleButton`s) | verified on device (`FilterChip` row) |
| `styles.picker-segmented-overflow` | the segmented picker in a space narrower than its options | Options that do not fit move to a More menu; the selected one is always shown, and all return when there is room. | harness `styles` (`SelectorBar` and `DropDownButton`) | not implemented | not implemented |
| `styles.picker-segmented-edge` | the segmented picker | Its first label, not the room before it, lines up with the views above and below. | harness `styles` | not applicable (segments have a border) | not applicable (segments have a border) |
| `styles.link-label` | `Link(destination: …) { HStack { Image(…); Text("Our site") } }` | The link shows its label, not its address, and is named by it. | harness `styles` (`HyperlinkButton`) | not checked | not checked |
| `styles.link-bordered` | `Link("Our terms", destination: …).buttonStyle(.bordered)` | The link is a push button, as high as the others. | harness `styles` (`Button`) | not checked | not checked |
| `styles.menu-prominent` | `Menu("Main") { … }.buttonStyle(.borderedProminent)` | The menu's button is filled with the accent color, as a prominent button is, and keeps its arrow. | harness `styles` (`DropDownButton`) | not checked | not checked |
| `styles.field-height` | `TextField(…).textFieldStyle(.roundedBorder)` | On Windows a one-line field is 32 high, like the buttons beside it. | harness `styles` | platform default | platform default |
| `styles.picker-inline` | `Picker("Flavor", …).pickerStyle(.inline)` | Every option is shown under the label, with the selected one marked; choosing one updates the binding. | harness `styles` (`RadioButtons`) | harness `styles` (grouped `GtkCheckButton` radios) | verified on device (`RadioButton` rows) |
| `styles.button-height` | Bordered buttons with an icon, small text or body text | On Windows every bordered button is at least 32 high, so a row of them lines up; a plain button hugs its label and a smaller `.frame(height:)` wins. | harness `styles` | platform default | platform default |
| `controls.button-symbol` | `Button("Title", systemImage:)` | The symbol is beside the title. With `.labelStyle(.iconOnly)` it is alone, and the title is what a screen reader says. | harness `textediting` | not checked | not checked |
| `styles.textfield` | `.textFieldStyle(.plain)`, `.textFieldStyle(.roundedBorder)` | A plain field has no box or border; a rounded-border field keeps its box. | harness `styles` | harness `styles` (`.flat` vs default `GtkEntry`) | verified on device (`BasicTextField` vs `OutlinedTextField`) |
| `styles.tint` | `Toggle(…).tint(.orange)` | The control's accent (the switch's on track) is the tint color. | harness `styles` (lightweight accent resources) | harness `styles` (scoped CSS `:checked` tint) | verified on device (`SwitchDefaults.colors` orange track) |
| `styles.list-inset` | `List { … }.listStyle(.inset)` | Rows sit on a rounded card inset from the edges. | harness `styles` | harness `styles` (`.boxed-list` `GtkListBox`) | verified on device (rounded tonal `Surface` card + dividers) |
| `styles.badge` | `Text("Inbox").badge(3)` in a List; `.tabItem { … }.badge(2)` | The row shows a 3 at its trailing edge, and the tab shows a 2. | harness `styles` (`InfoBadge`) | harness `styles` (label + tab badge) | verified on device (`Badge` trailing in List + `BadgedBox` on `NavigationBarItem`) |
| `styles.image-mode` | `Image("tepui-sample").resizable().aspectRatio(contentMode: .fit / .fill).frame(width: 80, height: 60)` | Named images load. With `.fit` the whole image fits inside the frame; with `.fill` it covers the frame, and without `.clipped()` it overflows. | harness `styles` (`Stretch.Uniform` / `UniformToFill`) | harness `styles` (`GtkPicture` `contain` / `cover`) | verified on device (Android `assets/` loader + `ContentScale.Fit` / `Crop`) |
| `styles.svg-style-sheet` | `Image("tepui-styled")`, an SVG whose shapes take their fill from a `<style>` sheet by class | The shapes are drawn in their colors. | harness `vector`; `SvgStylesTests` | not checked | not checked |
| `styles.minimum-scale` | `Text(…).lineLimit(1).minimumScaleFactor(0.5)` in a narrow frame | The line gets smaller until it fits, but no smaller than its limit: past that it ends in an ellipsis. A line that fits keeps its size. | harness `styles` | unit test | unit test |
| `styles.control-group` | `ControlGroup("Edit") { … }.controlGroupStyle(.menu)`, or a `ControlGroupStyle` of the app's | A button with the label opens a menu of the controls; the app's style gets the label and the controls. In other styles the controls are in a row, without the label. | unit test | unit test | device: a control group can be a menu |
| `styles.text-editor` | `TextEditor(text:).textEditorStyle(.plain)` | The editor has no border. `.textFieldStyle` doesn't change it. | harness `pages` | frame removed, not checked | device: a plain text editor shows its text |
| `styles.page-dots` | `TabView { … }.tabViewStyle(.page(indexDisplayMode: .never))` | The pages have no dots, and can still be swiped; a `TabView` of pages needs neither a selection nor tab items. `.indexViewStyle(.page(backgroundDisplayMode: .always))` puts a background behind the dots. | harness `pages`; swiping was not checked | tabs instead, which stay: there is no swipe | device: pages without dots |
| `styles.arrangement` | `ArrangementView { … } secondary: { … }.arrangementViewStyle(.split / .overlay)` | The views share the longer side in halves, or as `splitArrangementLayoutRatio`, `…LayoutSize` and `…FixedLayoutSize` say; the secondary view's wish goes first. In two compact size classes, or if the style's axes don't allow the split, there is only the primary view. In an overlay the primary view is in front. A fold of an Android display that is partly open comes between the two in both styles. `layoutPriority` doesn't choose whose wish goes first yet. | not checked | `liveArrangements` | device: an arrangement puts its views next to each other |

Accepted without effect outside Apple's platforms: `.presentedWindowStyle`, `.presentedWindowToolbarStyle`,
`.toolbarForegroundStyle`, `.windowToolbarLabelStyle`, `.horizontalRadioGroupLayout` and
`.navigationSplitViewStyle(.prominentDetail)`. Styles of tables, text editors and split views can only be
chosen, and not written: Apple gives them nothing to draw either.

Entry points: `tepui_demo_create_winui_styles_session`, `tepui_demo_create_android_styles_session`.

WinUI notes:
- `.pickerStyle(.menu)` / `automatic` stays a `ComboBox`.
- `.listStyle(.sidebar)` uses compact rows on the pane background; `plain` / `automatic` rows are flush with the edges.
- `.tint` sets the Fluent lightweight-styling accent keys (switch, slider, check box, radio, accent button, hyperlink, progress) on the view, so the controls inside it use the tint too.
- A non-numeric `.badge("New")` shows as a dot, because `InfoBadge` can't display text.
- `Image(_ name:)` looks for `Assets/<name>` with an image extension next to the app. `Image(filePath:)` and URL images load from that location.

Asset catalogs, everywhere: of an image set the file with the highest scale is used, in the size in points that the
scale gives it, and the one for the dark appearance in the dark (not for images inside a `Text` or a `Canvas`). A set
that Xcode renders as a template, or `.renderingMode(.template)`, is drawn in the foreground color on Linux and Android,
and as it is on Windows. PDF files aren't drawn: export them as SVG or PNG. Next to a catalog, `name@2x.png` and
`name@3x.png` count as in Xcode.
