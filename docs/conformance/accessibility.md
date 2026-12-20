# Accessibility (`a11y.*`)

Platform-neutral cases using `TepAccessibilityDemoView` (`Examples/TepNativeDemo`).

| Case | SwiftUI source | Expectation | WinUI 3 | Android |
| --- | --- | --- | --- | --- |
| `a11y.value` | `Text("Volume").accessibilityValue("\(volume) percent")` | Assistive technology reads the value with the element ("Volume, 50 percent") and the new value after state changes. | harness `a11y` (UIA ItemStatus) | wired (`semantics { stateDescription }`) + verified on device |
| `a11y.hidden` | `Image(systemName:).accessibilityHidden(true)`, `VStack { … }.accessibilityHidden(true)` | The view and everything inside it are skipped; other views are still announced. | harness `a11y` (AccessibilityView.Raw) | verified on device (`clearAndSetSemantics` strips decorative nodes from UIAutomator/TalkBack tree) |

Entry points: `tepui_demo_create_winui_a11y_session`, `tepui_demo_create_android_a11y_session`.

On WinUI, `.accessibilityLabel` → `AutomationProperties.Name`, `.accessibilityHint` → `HelpText`,
`.accessibilityIdentifier` → `AutomationId`, `.accessibilityValue` → `ItemStatus` (WinUI has no
per-element value outside controls with a value pattern), and `.accessibilityHidden(true)` sets
`AccessibilityView.Raw` on the view and its descendants.
