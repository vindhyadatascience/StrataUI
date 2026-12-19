# NavigationStack chrome (`nav.*`)

Platform-neutral cases using `StrataNavigationDemoView` (`Examples/StrataNativeDemo`): a
`NavigationStack` whose root (`.navigationTitle("Inbox")`) has a value `NavigationLink`
("Open message") and a `Button("Delete all", role: .destructive)`; the destination is
titled "Message".

| Case | Expectation (SwiftUI) | WinUI 3 | Android |
| --- | --- | --- | --- |
| `nav.title` | The shown screen's title heads the stack, larger than body text. | harness `navigation` | not run |
| `nav.back` | No back button at the root; one appears after a push and pops back to the root. | harness `navigation` | not run |
| `nav.push` | Pushing shows "Message: Hello" and the title changes to "Message". | harness `navigation` | not run |
| `nav.destructive` | A `role: .destructive` button's label uses the system's critical (red) color. | harness `navigation` | not run |
| `tabs.adaptive` | A default (`.automatic` / `.sidebarAdaptable`) TabView is a sidebar when wide and a tab bar when narrow; its tabs stay visible and never overlap the content (no collapsed menu). | harness `showcase` (sidebar from 720px, also checked by resizing) | not run |
| `split.title` | A NavigationSplitView sidebar's `.navigationTitle` heads the sidebar (see split-view.md). | harness `split` | not run |

Entry points: `strata_demo_create_winui_navigation_session`, `strata_demo_create_android_navigation_session`.

On WinUI the title row is drawn inside the stack (a split view uses its pane header and header);
SwiftUI on macOS shows the title in the window toolbar instead. Large vs inline title display
modes are not distinguished yet.
