# Menu commands (`commands.*`)

Platform-neutral cases using `TepCommandsDemoApp` (`Examples/TepNativeDemo`): a
`WindowGroup` with `.commands { CommandMenu("Tools") { … }; CommandGroup(replacing: .help) { … };
CommandGroup(after: .newItem) { … }; CommandGroup(after: .sidebar) { Toggle … } }`.

| Case | Expectation (SwiftUI on macOS) | WinUI 3 | Android | GTK4 (Linux) |
| --- | --- | --- | --- | --- |
| `commands.menubar` | The commands form the window's menu bar above its content. Groups go into their standard menu (File, Edit, View, Window, Help), custom `CommandMenu`s sit between View and Window, and `Divider` is a separator. Edit has Undo and Redo, unless the app replaces them. | harness `commands` (`MenuBar`) | verified on device (horizontal M3 menu bar + `DropdownMenu`) | harness `commands` (horizontal `GtkBox.menubar` + flat `GtkMenuButton`s) |
| `commands.invoke` | Choosing an item runs its `Button` action. This covers custom menus, groups and a nested `Menu`, which becomes a submenu. | harness `commands` | verified on device (`Tools` → `More` → `Deep Tool`) | harness `commands` (`Deep Tool` invoked) |
| `commands.toggle` | A `Toggle` is a checkable item bound to its state. | harness `commands` (`ToggleMenuFlyoutItem`) | verified on device (`View` → `✓ Show Sidebar`) | harness `commands` (`Show Sidebar` toggle) |
| `commands.shortcut` | `.keyboardShortcut` is the item's shortcut and appears in the menu (⌘ maps to Ctrl). | harness `commands` (`KeyboardAccelerator`) | verified on device (`Ctrl+Shift+R` hint) | harness `commands` (`GtkShortcutController` `<Control><Shift>r`) |
| `commands.windows` | A scene has a command that opens its window, with the scene's `.keyboardShortcut`: in the Window menu for a `Window`, File for a named `WindowGroup` and View for a `UtilityWindow`. The menus are those of the first window. Without a shortcut the commands are there only if the app has menus anyway, and not on phones. `.commandsRemoved()` leaves it out. | shared logic, not looked at | shared logic, not looked at | looked at in an app: Ctrl+0, Ctrl+J and Ctrl+, open windows |
| `commands.undo-keys` | In a focused text field Ctrl+Z (⌘Z) undoes the typing and Ctrl+Shift+Z (⇧⌘Z) brings it back. Anywhere else they are the menu's. | harness `undokeys` | not checked | not checked |

Entry points: `tepui_demo_create_winui_commands_session`, `tepui_demo_create_android_commands_session`.

TepCore renders `.commands` as views: a `vStack` marked `hostsCommandMenus` whose first
children are `.menu` nodes marked `isCommandMenu`, followed by the window content. On WinUI the
stack becomes a `MenuBar` over the content, and each menu's views become `MenuFlyoutItem`s,
`ToggleMenuFlyoutItem`s, `MenuFlyoutSeparator`s and `MenuFlyoutSubItem`s. On Android Jetpack
Compose the stack becomes a horizontal Material 3 menu bar (`commandMenuRole == "bar"`) with
`DropdownMenu`s supporting buttons, checkable toggles, dividers, expandable nested submenus, and
trailing shortcut hints (`Ctrl+Shift+R`). On Linux GTK4 the stack splits into a horizontal
`GtkBox.menubar` holding flat `GtkMenuButton`s above a `GtkSeparator` and expanding content box.
`CommandGroup(replacing:)` has no system items to replace on non-Apple platforms, so it adds its
items like `after:`/`before:`.
