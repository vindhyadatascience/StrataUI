# Controls & structural containers (`controls.*`)

Platform-neutral conformance cases using `TepControlsDemoView` (`Examples/TepNativeDemo/TepNativeDemo.swift`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `controls.slider` | `Slider(value: $level, in: 0...100)` | Native range slider renders with valid bounds and reflects the bound value. | harness `controls` (`Slider`) | harness `controls` (`GtkScale`) | harness `controls` (`Slider`) |
| `controls.slider-details` | `Slider(value:in:step:neutralValue:enabledBounds:label:tick:onEditingChanged:)`, `.sliderThumbVisibility(.hidden)` | Marks at the ticks, with their labels; the track is filled from the neutral value; only an enabled value can be chosen; one drag has one beginning and one end. Without a step any value can be chosen. | harness `sliders` | not checked | not checked |
| `controls.progress-frame` | `ProgressView().frame(height: 90)`, `.frame(minHeight: 90)` | The spinner keeps its size and shape in the middle of the frame. | harness `controls` | not checked | not checked |
| `menu.native` | `Menu` with buttons, a `Section`, `Toggle`, `Picker`, `Divider` and a nested `Menu` | The platform's own menu: icons, a caption and a line for the section, a checkable item, a submenu of choices, a submenu. Content a menu can't hold (a field, a spinner) shows in a pop-up instead. | harness `layout` (`MenuFlyout`) | not checked | not checked |
| `menu.items` | The same menu | An item runs its action and closes the menu; checks follow the state. | harness `layout` | not checked | not checked |
| `menu.alert` | `.alert` on a button in the menu | Choosing the item closes the menu and shows the alert. | harness `layout` | not checked | not checked |
| `menu.context` | `.contextMenu` | The same kind of menu on right-click. | harness `layout` | not checked | not checked |
| `controls.stepper` | `Stepper("Step: \\(stepCount)", value: ...)` | Native stepper renders label and increment/decrement controls. | harness `controls` (`NumberBox` / buttons) | harness `controls` (`GtkSpinButton`) | harness `controls` (`Stepper` row) |
| `controls.progress-styles` | `ProgressView(value: 0.65).progressViewStyle(.linear)` & `ProgressView().progressViewStyle(.circular)` | Linear style renders a horizontal bar; circular style renders an indeterminate spinner/ring. | harness `controls` (`ProgressBar` + `ProgressRing`) | harness `controls` (`GtkProgressBar` + `GtkSpinner`) | harness `controls` (`LinearProgressIndicator` + `CircularProgressIndicator`) |
| `controls.gauge` | `Gauge(value: 0.72, in: 0...1) { Text("Load") }` | Native progress/gauge bar displays normalized value. | harness `controls` (`ProgressBar`) | harness `controls` (`GtkLevelBar`) | harness `controls` (`LinearProgressIndicator`) |
| `controls.pickers` | `DatePicker("Launch Date", ...)` & `ColorPicker("Accent", ...)` | Native date and color pickers render with titles and selection state. | harness `controls` (`CalendarDatePicker` / `ColorPicker`) | harness `controls` (`GtkCalendar` / `GtkColorDialogButton`) | harness `controls` (M3 date/color pickers) |
| `controls.editor-link` | `TextEditor(text: $notes)` & `Link("TepUI Docs", destination: ...)` | Multiline text editor and clickable hyperlink render natively. | harness `controls` (`TextBox` multiline + `HyperlinkButton`) | harness `controls` (`GtkTextView` + `GtkLinkButton`) | harness `controls` (multiline `OutlinedTextField` + `TextButton`) |
| `link.open-url` | `Link` by itself and in a `Menu`, inside `.environment(\.openURL, …)` | A press goes to the app's `openURL`, which may leave it to the system. | harness `styledtext` | TepCore test `GTK4LiveBackendTests` (by itself) | not checked |
| `controls.groupbox` | `GroupBox("Summary") { Text("Grouped metrics") }` | Container renders titled card framing its children. | harness `controls` (`Border` card) | harness `controls` (`GtkFrame`) | harness `controls` (`Card`) |
| `controls.disclosure` | `DisclosureGroup("Advanced", isExpanded: $expanded)` | Starts collapsed (`Secret detail` absent); toggling reveals child content live. | harness `controls` (`Expander`) | harness `controls` (`GtkExpander`) | harness `controls` (M3 expandable section) |
| `controls.disclosure-label` | `DisclosureGroup { … } label: { … }` with no binding | The label view is the header; starts collapsed and opens on its own. | harness `controls` (`Expander`) | not checked | not checked |
| `controls.disabled-help` | `Button("Disabled Action") {}.disabled(true).help("Unavailable right now")` | Disabled button is non-interactive and carries tooltip/help text. | harness `controls` (`IsEnabled == false` + `ToolTipService`) | harness `controls` (`sensitive == false` + `tooltip-text`) | harness `controls` (`enabled = false` + tooltip) |

Entry points: `tepui_demo_create_winui_controls_session`, `tepui_demo_create_android_controls_session`.
