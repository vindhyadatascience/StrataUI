# Accessibility (`a11y.*`)

Platform-neutral cases using `TepAccessibilityDemoView` (`Examples/TepNativeDemo`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `a11y.value` | `Text("Volume").accessibilityValue("\(volume) percent")` | Assistive technology reads the value with the element ("Volume, 50 percent") and the new value after state changes. | harness `a11y` (UIA ItemStatus) | harness `a11y` (`GTK_ACCESSIBLE_PROPERTY_VALUE_TEXT`) | wired (`semantics { stateDescription }`) + verified on device |
| `a11y.tap-name` | A view with `.onTapGesture` | It is announced by the texts in it, or by the first `.accessibilityLabel` where its parts have their own. | harness `a11y` | not checked | not checked |
| `a11y.button-name` | A `Button` or `Menu` whose label is an icon and texts | It is announced by the texts in its label, joined with commas, and follows them; hidden parts are left out and an `.accessibilityLabel` wins. | harness `a11y` | not checked | not checked |
| `a11y.hidden` | `Image(systemName:).accessibilityHidden(true)`, `VStack { … }.accessibilityHidden(true)` | The view and everything inside it are skipped; other views are still announced. | harness `a11y` (AccessibilityView.Raw) | harness `a11y` (recursive `GTK_ACCESSIBLE_STATE_HIDDEN`) | verified on device (`clearAndSetSemantics` strips decorative nodes from UIAutomator/TalkBack tree) |
| `a11y.actions` | `.accessibilityAction`, `.accessibilityActions { … }`, `.accessibilityAdjustableAction`, `.accessibilityScrollAction`, `.accessibilityZoomAction` | A screen reader lists the actions of the view, and runs them. In `accessibilityActions`, each button that can be used is one, by the text of its label. Zooming is the actions "Zoom in" and "Zoom out". | The default action is UI Automation's Invoke (`TepWinUI.Harness --scenario spokenactions`). The others are in a menu for the context menu key, Shift+F10 and Narrator, with GTK's names | `liveAccessibilityActions` (the widget's action group, which AT-SPI lists) | `screenReadersGetTheActions` (semantics actions) |
| `a11y.content` | `.accessibilityCustomContent("Age", "3")` | More about a view. With `.high` importance it is read after its value. Otherwise the desktops read it last, and Android has it in the menu of the view's actions. | shared test `HeaderAndContentTests` | shared test `HeaderAndContentTests` | not checked |
| `a11y.transparent` | `pane.opacity(isShown ? 1 : 0)` | A view at opacity 0, and what is inside it, is skipped, down to the parts of its controls. | harness `a11y` | not checked | not checked |
| `a11y.settings` | `@Environment(\.accessibilityVoiceOverEnabled)`, `accessibilityReduceMotion`, `colorSchemeContrast`, `legibilityWeight`, `accessibilityInvertColors`, and the same in `UIAccessibility` | They have what the person has set up, at the start and after a change. Linux and Windows have no bold text and no inverted colors to tell of. | harness `a11y`; test `tepui_winui_set_accessibility` | test `GTK4LiveBarsTests`, `liveAccessibilitySettings` (animations; the screen reader was checked by hand on a session bus) | test `theAppHearsWhatIsSetUpForAccessibility`, device screen `easier` |
| `hit.transparent`, `hit.disallowed` | `.opacity(0)`, `.allowsHitTesting(false)` | Clicks and taps pass through to what is behind. | harness `a11y` (`IsHitTestVisible`) | property only, not applied | property only, not applied |

Entry points: `tepui_demo_create_winui_a11y_session`, `tepui_demo_create_android_a11y_session`.

What only Apple's screen reader has, so that it is accepted without effect elsewhere: rotors of an app's
own, a point of a view to act on (`.accessibilityActivationPoint`), dragging
(`.accessibilityDragPoint`, `.accessibilityDropPoint`), and areas that touches go straight to
(`.accessibilityDirectTouch`). `.accessibilityFocused` and `.accessibilityDefaultFocus` move TalkBack;
GTK can't move a screen reader's focus. `AccessibilityAttachmentModifier`, the type that Apple's
modifiers return, isn't there: write `some View`.

On WinUI, `.accessibilityLabel` → `AutomationProperties.Name`, `.accessibilityHint` → `HelpText`,
`.accessibilityIdentifier` → `AutomationId`, `.accessibilityValue` → `ItemStatus` (WinUI has no
per-element value outside controls with a value pattern), and `.accessibilityHidden(true)` sets
`AccessibilityView.Raw` on the view and its descendants.
