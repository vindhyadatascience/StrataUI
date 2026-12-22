# Toolbars (`toolbar.*`)

Platform-neutral cases using `TepToolbarDemoView` (`Examples/TepNativeDemo`): a
NavigationStack screen (a List titled "Inbox") with items in every placement.

| Case | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- |
| `toolbar.bar` | Top items sit in one row between the navigation title and the content. | harness `toolbar` | harness `toolbar` (`GtkCenterBox`) | verified on device |
| `toolbar.placement` | `.navigation` / `.cancellationAction` leading; `.principal` centered; `.automatic`, `.primaryAction`, `.confirmationAction`, `.secondaryAction`, `.destructiveAction` and bare views trailing. | harness `toolbar` | harness `toolbar` (pixel-ordered L/C/R) | verified on device |
| `toolbar.bottom` | `.bottomBar` / `.status` items in a row at the bottom of the screen. | harness `toolbar` | harness `toolbar` (horizontal bottom bar) | verified on device |
| `toolbar.keyboard` | `.keyboard` items are not shown (no on-screen keyboard bar on desktop). | harness `toolbar` | harness `toolbar` (unmapped/hidden) | verified on device |
| `toolbar.content` | The screen still fills its column; toolbar buttons work. | harness `toolbar` | harness `toolbar` (`Add` appends row) | verified on device |
| `toolbar.compact` | In a row too narrow for them, buttons with an icon and a title show only the icon; the title becomes the tooltip and stays the spoken name. | harness `toolbar` | not checked | not checked |
| `toolbar.page` | A column's `.toolbar` and that of the page in it make one row: the page's items on the inner side of the shared ones. They come and go with the page. | harness `longtitle` | not checked | not checked |
| `toolbar.window` | `.toolbar(.hidden, for: .windowToolbar)` hides the window's title and caption buttons; views that ignore the top safe area run up behind them, other content stays where it is. | harness `windowtoolbar` | not checked | no window title bar |
| `split.toolbar` | A sidebar's `.primaryAction` sits above the rows at the sidebar's trailing edge. | harness `split` | harness `split` (`Cart (0)` → `Cart (1)`) | verified on device |

Entry points: `tepui_demo_create_winui_toolbar_session`, `tepui_demo_create_android_toolbar_session`.

TepCore tags each item's views with `toolbarPlacement` (a `ToolbarItem` / `ToolbarItemGroup`
is a row carrying its placement; views placed directly in `.toolbar { }` are `automatic`). On
WinUI the toolbar is a command row above the view it modifies (below its navigation title), not
merged into the title row or a window-level command bar.
