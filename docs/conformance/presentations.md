# Presentation evaluation cases (`present.*`)

Platform-neutral cases for SwiftUI presentations: `.alert`, `.confirmationDialog`, `.sheet` and
`.popover`. Each case states what SwiftUI does. Every backend is scored against that.
All cases live in `TepPresentationDemoView` (`Examples/TepNativeDemo/TepNativeDemo.swift`):

| Target | Session export | How to run |
| --- | --- | --- |
| WinUI 3 (desktop) | `tepui_demo_create_winui_presentation_session` | `TepWinUI.Harness --scenario presentation` (automated) |
| Linux GTK4 (desktop) | `TepPresentationDemoView` (`TepApp`) | `GTK4Harness --scenario presentation` (`AdwAlertDialog`, `AdwDialog`, `GtkPopover`) |
| Android phone / tablet / desktop | `tepui_demo_create_android_presentation_session` | `Examples/AndroidDemo`: `TepJniBridge.createSession("tepui_demo_create_android_presentation_session")` |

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

| Case | WinUI 3 | GTK4 (Linux) | Android phone | Android tablet | Android desktop |
| --- | --- | --- | --- | --- | --- |
| `present.inline-free` | pass | pass (`GTK4Harness --scenario presentation`) | pass (verified on device) | not run | not run |
| `present.alert.actions` | pass | pass (`AdwAlertDialog`, `Status: deleted`) | pass (verified on device; `Status: deleted`) | not run | not run |
| `present.alert.escape` | pass | pass (`AdwAlertDialog`, Escape dismiss & reopen) | pass (verified on device; Back dismisses & reopens) | not run | not run |
| `present.confirmation.many-choices` | pass | pass (`AdwAlertDialog`, `Status: Green`) | pass (verified on device; bottom sheet → `Status: Green`) | not run | not run |
| `present.sheet.dismiss` | pass | pass (`AdwDialog`, `Done` + close → `2`) | pass (verified on device; `Done` + Back → `Sheet dismissals: 2`) | not run | not run |
| `present.popover.anchor` | pass | pass (`GtkPopover`, light-dismiss → `closed`) | pass (verified on device; bottom sheet → `Popover: closed` on Back) | not run | not run |

Notes for Android:
- Presentation nodes register a dismiss click action in TepCore, and `TepComposeHost` filters the alert message `Text` out of action buttons via `filterAlertActionChildren`, so `present.alert.actions`, `present.alert.escape`, `present.confirmation.many-choices`, `present.sheet.dismiss`, and `present.popover.anchor` all pass live on Android phone.
