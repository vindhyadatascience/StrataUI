# NavigationSplitView sidebar (`split.*`)

Platform-neutral cases using `TepSplitViewDemoView` (`Examples/TepNativeDemo`), shaped like
the corpus's NavigationStackExample menu: a sidebar `List(Category.allCases, selection:)` of
`NavigationLink(value:)` rows with `Label`s, inside a `Group` that carries `.navigationTitle("Menu")`
and a `.toolbar` button; the detail column shows "Pick a category" or "Showing <name>".

| Case | Expectation (SwiftUI) | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- |
| `split.sidebar-items` | Food, Drinks and Desserts are visible in a sidebar beside the detail, at any desktop window width. | harness `split` | harness `split` (`AdwNavigationSplitView`) | verified on device (`ModalNavigationDrawer` on phone; permanent side-by-side sidebar verified at 832dp expanded width) |
| `split.toolbar` | The sidebar's toolbar button ("Cart (0)") is visible. | harness `split` (shown under the list, not in a title bar) | harness `split` (`Cart (0)` → `Cart (1)`) | verified on device (trailing sidebar toolbar row) |
| `split.columns` | A non-greedy detail view is centered in the detail column. | harness `split` | harness `split` | verified on device |
| `split.select` | Choosing Drinks sets the `selection` binding: the detail shows "Showing Drinks". A `NavigationLink(value:)` in a `List(selection:)` selects its value instead of pushing it. | harness `split`; TepCore test `ListSelectionLinkTests` | harness `split` (`Showing Drinks` + `.accent`) | verified (TepCore `ListSelectionLinkTests` + Compose list click) |
| `split.rows` | Rows span the sidebar with leading content and no button chrome; only the selected row is highlighted. | harness `split` | harness `split` (`.flat` rows + `.accent` selection) | verified on device (flat leading rows + `secondaryContainer` highlight) |
| `split.push` | A link in the detail column pushes onto the column, with a title row and Back button, without a `NavigationStack`. Back shows the detail with its state; a new selection in a leading column starts the detail over. | harness `split` | shared core; not checked on device | shared core; not checked on device |
| `split.sidebar-native` | A sidebar of label rows is the platform's own navigation list, with the chosen row selected. | harness `sidebar` (`NavigationView.MenuItems`) | not checked | not checked |
| `split.sidebar-footer` | Buttons in `.safeAreaInset(edge: .bottom)` on the sidebar's list, and buttons and menus in its toolbar, stay at the bottom of the sidebar; each runs its action once, or opens its menu, and never takes the selection. | harness `sidebar` (`FooterMenuItems`, icons in the compact rail) | not checked | not checked |
| `split.sidebar-rail` | The platform's own button folds the sidebar, to its symbols where the platform has that, and it stays as the person left it when the window changes size. `.toolbar(removing: .sidebarToggle)` takes the button away. | harness `sidebar` | not checked | not checked |
| `split.sidebar-kept` | A sidebar that turns from navigation items to a list and back any number of times stays usable, also after .NET has collected memory in between. | harness `sidebar` | not checked | not checked |

Entry points: `tepui_demo_create_winui_split_session`, `tepui_demo_create_winui_sidebar_session`, `tepui_demo_create_android_split_session`.

Not covered yet: the "Menu" title (strata-637.6), SF Symbol glyphs beyond the small built-in table
(rows show a placeholder icon), and toolbar items in a title bar.
