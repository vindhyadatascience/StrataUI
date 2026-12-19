# Presentation evaluation cases (`present.*`)

Platform-neutral cases for SwiftUI presentations: `.alert`, `.confirmationDialog`, `.sheet` and
`.popover`. Each case states what SwiftUI does. Every backend is scored against that.
All cases live in `StrataPresentationDemoView` (`Examples/StrataNativeDemo/StrataNativeDemo.swift`):

| Target | Session export | How to run |
| --- | --- | --- |
| WinUI 3 (desktop) | `strata_demo_create_winui_presentation_session` | `StrataWinUI.Harness --scenario presentation` (automated) |
| Android phone / tablet / desktop | `strata_demo_create_android_presentation_session` | `Examples/AndroidDemo`: `StrataJniBridge.createSession("strata_demo_create_android_presentation_session")` |

| Case | SwiftUI source | Expected (all form factors) |
| --- | --- | --- |
| `present.inline-free` | All four modifiers, none presented | Nothing presented appears in the window. Only the views the modifiers are attached to are visible. |
| `present.alert.actions` | `.alert("Delete item?", isPresented:) { Button("Delete", role: .destructive){…}; Button("Cancel", role: .cancel){…} } message: { Text("This cannot be undone.") }` | A modal alert shows the title, the message and two buttons. Cancel sits in the platform's cancel position, and the destructive action is not the default (Enter) button. Tapping Delete runs its action ("Status: deleted") and closes the alert. |
| `present.alert.escape` | Same alert, dismissed with Escape, Back or a tap outside | The alert closes without running an action, and `isPresented` turns false, so pressing "Show Alert" opens it again. |
| `present.confirmation.many-choices` | `.confirmationDialog("Choose a color", isPresented:) { Red, Green, Blue, Cancel(role: .cancel) }` | All the choices show, with Cancel set apart. Choosing Green runs its action ("Status: Green") and closes the dialog. |
| `present.sheet.dismiss` | `.sheet(isPresented:, onDismiss:) { … Button("Done") { dismiss() } }` | The sheet shows its content modally. Both `dismiss()` and a native dismissal (Escape, or swiping down on phone) close it and run `onDismiss` once each ("Sheet dismissals: 1", then 2). |
| `present.popover.anchor` | `.popover(isPresented:) { Text("Popover body") }` | The body shows in a popover anchored to its button, and "Popover: open" is shown. A light dismiss closes it and "Popover: closed" is shown. |

Per-form-factor expectations, where SwiftUI itself differs:
- **Phone:** a confirmationDialog is an action sheet from the bottom. A sheet is a bottom sheet
  that can be swiped down. A popover becomes a sheet.
- **Tablet / desktop:** a confirmationDialog is a centered dialog or a popover. A sheet is a
  centered modal card. A popover is anchored to its source view.
- **WinUI 3:** alert, confirmationDialog and sheet render as a `ContentDialog`. With two actions
  or fewer, an alert uses the dialog's own buttons. With more, they show as a column of buttons.
  A popover renders as a `Flyout`.

## Scorecard

| Case | WinUI 3 | Android phone | Android tablet | Android desktop |
| --- | --- | --- | --- | --- |
| `present.inline-free` | pass | not run | not run | not run |
| `present.alert.actions` | pass | not run | not run | not run |
| `present.alert.escape` | pass | not run | not run | not run |
| `present.confirmation.many-choices` | pass | not run | not run | not run |
| `present.sheet.dismiss` | pass | not run | not run | not run |
| `present.popover.anchor` | pass | not run | not run | not run |

Notes for Android:
- Before this change, presentation nodes registered no click action, so a Compose
  `onDismissRequest` (which sends a click on the presentation) was ignored and `isPresented`
  stayed true. StrataCore now handles that click by turning the presentation off.
  `present.alert.escape` and `present.sheet.dismiss` exercise this.
- The Compose host renders every child after the first as an alert button, including the
  message `Text`. Expect `present.alert.actions` to show the message twice there until the
  host skips it.
