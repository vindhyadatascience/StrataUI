# Toolbars (`toolbar.*`)

Platform-neutral cases using `StrataToolbarDemoView` (`Examples/StrataNativeDemo`): a
NavigationStack screen (a List titled "Inbox") with items in every placement.

| Case | Expectation | WinUI 3 | Android |
| --- | --- | --- | --- |
| `toolbar.bar` | Top items sit in one row between the navigation title and the content. | harness `toolbar` | verified on device |
| `toolbar.placement` | `.navigation` / `.cancellationAction` leading; `.principal` centered; `.automatic`, `.primaryAction`, `.confirmationAction`, `.secondaryAction`, `.destructiveAction` and bare views trailing. | harness `toolbar` | verified on device |
| `toolbar.bottom` | `.bottomBar` / `.status` items in a row at the bottom of the screen. | harness `toolbar` | verified on device |
| `toolbar.keyboard` | `.keyboard` items are not shown (no on-screen keyboard bar on desktop). | harness `toolbar` | verified on device |
| `toolbar.content` | The screen still fills its column; toolbar buttons work. | harness `toolbar` | verified on device |
| `split.toolbar` | A sidebar's `.primaryAction` sits above the rows at the sidebar's trailing edge. | harness `split` | verified on device |

Entry points: `strata_demo_create_winui_toolbar_session`, `strata_demo_create_android_toolbar_session`.

StrataCore tags each item's views with `toolbarPlacement` (a `ToolbarItem` / `ToolbarItemGroup`
is a row carrying its placement; views placed directly in `.toolbar { }` are `automatic`). On
WinUI the toolbar is a command row above the view it modifies (below its navigation title), not
merged into the title row or a window-level command bar.
