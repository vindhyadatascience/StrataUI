# State, data flow & input (`stateflow.*`)

Platform-neutral conformance cases using `TepStateFlowDemoView` (`Examples/TepNativeDemo/TepNativeDemo.swift`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `stateflow.initial-objects` | `@StateObject`, `@ObservedObject`, `@EnvironmentObject`, `@FocusedValue`, `@FocusedBinding`, `PreferenceKey` | Initial reconciled tree reflects live `ObservableObject` counts, focused values/bindings, and `.onPreferenceChange` propagation. | harness `stateflow` (`TextBlock`) | harness `stateflow` (`GtkLabel`) | harness `stateflow` (`TepComposeConformanceTest`) |
| `stateflow.object-receive-scene` | `@StateObject`, `@ObservedObject`, `@EnvironmentObject`, `@SceneStorage`, `.onReceive`, `@Environment(\.openURL)`, `@Environment(\.layoutDirection)` | Clicking `"Bump StateObject"` increments `@Published` count across observed & environment children, updates `@SceneStorage`, and fires `.onReceive`. | harness `stateflow` (`Button` + live state) | harness `stateflow` (`GtkButton` + live state) | harness `stateflow` (`TepComposeConformanceTest`) |
| `stateflow.on-disappear` | `.onDisappear` | Toggling `"Transient Child"` off invokes `.onDisappear` and updates status text. | harness `stateflow` (`Button` + unmount hook) | harness `stateflow` (`GtkButton` + unmount hook) | harness `stateflow` (`TepComposeConformanceTest`) |
| `stateflow.toggle-styles-and-inputs` | `.toggleStyle(.checkbox)`, `.toggleStyle(.button)`, `ViewModifier`, `.onSubmit`, `.onLongPressGesture`, `.onKeyPress` | Native checkbox and button/chip toggles render with distinct native controls; custom `ViewModifier` and input targets mount cleanly. | harness `stateflow` (`CheckBox` + `ToggleButton`) | harness `stateflow` (`GtkCheckButton` + `GtkToggleButton`) | harness `stateflow` (`Checkbox` + `FilterChip`) |
| `stateflow.incoming-link` | `.onOpenURL` | A link another program opens reaches every mounted `.onOpenURL`, and one that arrives before any is mounted waits for the first. | harness `stateflow`; `IncomingLinksTests`, `WinUIIncomingLinkTests` | not checked | not checked |
| `stateflow.focus-lost` | The control with the focus is disabled, or taken out of the page | Nothing else gets the focus. A disabled button has it again when it is enabled; a text field, or a control with a `@FocusState`, has lost it for good, and the state is false, also when another view with the same state takes its place. | harness `lostfocus` | test `disabledFocus` (text fields) | device `lostFocus` (text fields, by touch; without touch Android gives the focus to the first view) |

Entry points: `tepui_demo_create_winui_stateflow_session`, `tepui_demo_create_android_stateflow_session`.
