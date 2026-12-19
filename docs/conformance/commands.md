# Menu commands (`commands.*`)

Platform-neutral cases using `StrataCommandsDemoApp` (`Examples/StrataNativeDemo`): a
`WindowGroup` with `.commands { CommandMenu("Tools") { … }; CommandGroup(replacing: .help) { … };
CommandGroup(after: .newItem) { … }; CommandGroup(after: .sidebar) { Toggle … } }`.

| Case | Expectation (SwiftUI on macOS) | WinUI 3 | Android |
| --- | --- | --- | --- |
| `commands.menubar` | The commands form the window's menu bar above its content. Groups go into their standard menu (File, Edit, View, Window, Help), custom `CommandMenu`s sit between View and Window, and `Divider` is a separator. | harness `commands` (`MenuBar`) | not run |
| `commands.invoke` | Choosing an item runs its `Button` action. This covers custom menus, groups and a nested `Menu`, which becomes a submenu. | harness `commands` | not run |
| `commands.toggle` | A `Toggle` is a checkable item bound to its state. | harness `commands` (`ToggleMenuFlyoutItem`) | not run |
| `commands.shortcut` | `.keyboardShortcut` is the item's shortcut and appears in the menu (⌘ maps to Ctrl). | harness `commands` (`KeyboardAccelerator`) | not run |

Entry points: `strata_demo_create_winui_commands_session`, `strata_demo_create_android_commands_session`.

StrataCore renders `.commands` as views: a `vStack` marked `hostsCommandMenus` whose first
children are `.menu` nodes marked `isCommandMenu`, followed by the window content. On WinUI the
stack becomes a `MenuBar` over the content, and each menu's views become `MenuFlyoutItem`s,
`ToggleMenuFlyoutItem`s, `MenuFlyoutSeparator`s and `MenuFlyoutSubItem`s. Backends without a
menu bar show the menus as menu buttons. `CommandGroup(replacing:)` has no system items to
replace on Windows, so it adds its items like `after:`/`before:`.
