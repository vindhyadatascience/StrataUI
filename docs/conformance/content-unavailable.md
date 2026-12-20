# ContentUnavailableView (`unavailable.*`)

Platform-neutral cases using `TepContentUnavailableDemoView` (`Examples/TepNativeDemo`): three
`ContentUnavailableView`s stacked with Dividers, each taking an equal share of the window.

| Case | Expectation (SwiftUI) | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- |
| `unavailable.standard` | `ContentUnavailableView("No Mail", systemImage: "tray", description: Text(...))`: a large dimmed symbol, the title, and a dimmed description, centered horizontally and vertically in its area. | harness `unavailable` | harness `unavailable` (`AdwStatusPage`) | verified on device |
| `unavailable.custom` | The `label:` / `description:` / `actions:` form shows its views centered; the "Retry" action runs (the count updates). | harness `unavailable` | harness `unavailable` (`adw_status_page_set_child`) | verified on device |
| `unavailable.search` | `ContentUnavailableView.search(text: "zzz")` shows "No Results for “zzz”" and "Check the spelling or try a new search." | harness `unavailable` | harness `unavailable` (`AdwStatusPage`) | verified on device |

Entry points: `tepui_demo_create_winui_unavailable_session`, `tepui_demo_create_android_unavailable_session`.

"tray" has no glyph in the semantic symbol table yet, so WinUI shows the placeholder symbol
(strata-637.19).
