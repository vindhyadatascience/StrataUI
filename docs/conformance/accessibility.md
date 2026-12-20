# Accessibility (`a11y.*`)

Platform-neutral cases using `TepAccessibilityDemoView` (`Examples/TepNativeDemo`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `a11y.value` | `Text("Volume").accessibilityValue("\(volume) percent")` | Assistive technology reads the value with the element ("Volume, 50 percent") and the new value after state changes. | harness `a11y` (UIA ItemStatus) | harness `a11y` (`GTK_ACCESSIBLE_PROPERTY_VALUE_TEXT`) | wired (`semantics { stateDescription }`) + verified on device |
| `a11y.hidden` | `Image(systemName:).accessibilityHidden(true)`, `VStack { … }.accessibilityHidden(true)` | The view and everything inside it are skipped; other views are still announced. | harness `a11y` (AccessibilityView.Raw) | harness `a11y` (recursive `GTK_ACCESSIBLE_STATE_HIDDEN`) | verified on device (`clearAndSetSemantics` strips decorative nodes from UIAutomator/TalkBack tree) |

Entry points: `tepui_demo_create_winui_a11y_session`, `tepui_demo_create_android_a11y_session`.

On WinUI, `.accessibilityLabel` → `AutomationProperties.Name`, `.accessibilityHint` → `HelpText`,
`.accessibilityIdentifier` → `AutomationId`, `.accessibilityValue` → `ItemStatus` (WinUI has no
per-element value outside controls with a value pattern), and `.accessibilityHidden(true)` sets
`AccessibilityView.Raw` on the view and its descendants.
