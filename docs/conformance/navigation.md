# NavigationStack chrome (`nav.*`)

Platform-neutral cases using `TepNavigationDemoView` (`Examples/TepNativeDemo`): a
`NavigationStack` whose root (`.navigationTitle("Inbox")`) has a value `NavigationLink`
("Open message") and a `Button("Delete all", role: .destructive)`; the destination is
titled "Message".

| Case | Expectation (SwiftUI) | WinUI 3 | Android |
| --- | --- | --- | --- |
| `nav.title` | The shown screen's title heads the stack, larger than body text. | harness `navigation` | verified on device (`TopAppBar`) |
| `nav.back` | No back button at the root; one appears after a push and pops back to the root. | harness `navigation` | verified on device |
| `nav.push` | Pushing shows "Message: Hello" and the title changes to "Message". | harness `navigation` | verified on device |
| `nav.destructive` | A `role: .destructive` button's label uses the system's critical (red) color. | harness `navigation` | verified on device (`colorScheme.error`) |
| `tabs.adaptive` | A default (`.automatic` / `.sidebarAdaptable`) TabView is a sidebar when wide and a tab bar when narrow; its tabs stay visible and never overlap the content (no collapsed menu). | harness `showcase` (sidebar from 720px, also checked by resizing) | verified on device (`NavigationBar` on phone; `NavigationRail` verified at 832dp expanded width) |
| `split.title` | A NavigationSplitView sidebar's `.navigationTitle` heads the sidebar (see split-view.md). | harness `split` | verified on device |

Entry points: `tepui_demo_create_winui_navigation_session`, `tepui_demo_create_android_navigation_session`.

On WinUI the title row is drawn inside the stack (a split view uses its pane header and header);
SwiftUI on macOS shows the title in the window toolbar instead. Large vs inline title display
modes are not distinguished yet.
