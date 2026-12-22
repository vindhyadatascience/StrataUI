# Platform Control & Modifier Mapping Matrix

TepUI maps SwiftUI's semantic views and modifiers onto each platform's authentic native toolkit.

The Windows column describes what `TepWinUI.Host` renders today; what each row is checked
against is in [docs/conformance](conformance/README.md), and remaining WinUI gaps are listed in
[Sources/TepWinUI/README.md](../Sources/TepWinUI/README.md#known-gaps).

## Core Views & Controls

| SwiftUI | Apple (iOS/macOS) | Android (Skip) | Windows (`TepWinUI` — WinUI 3) | Linux (`TepGTK` — GTK4 + libadwaita) |
| :--- | :--- | :--- | :--- | :--- |
| `Text` | `SwiftUI.Text` | Compose `Text` | `TextBlock` | `GtkLabel` |
| `Button` | `SwiftUI.Button` | Compose `Button` | `Button` (`AccentButtonStyle` for `.borderedProminent`; critical brush for `.destructive`) | `GtkButton` (`.suggested-action` / `.destructive-action`) |
| `Toggle` | `SwiftUI.Toggle` | Compose `Switch` | Row of label + trailing `ToggleSwitch` (or `CheckBox` for `.checkbox`) | `GtkSwitch` / `AdwSwitchRow` / `GtkCheckButton` |
| `TextField` | `SwiftUI.TextField` | Compose `OutlinedTextField` | `TextBox` | `GtkEntry` / `AdwEntryRow` |
| `SecureField` | `SwiftUI.SecureField` | Compose `OutlinedTextField` | `PasswordBox` | `GtkPasswordEntry` / `AdwPasswordEntryRow` |
| `TextEditor` | `SwiftUI.TextEditor` | Compose `BasicTextField` | `TextBox` (`AcceptsReturn = true`) | `GtkTextView` (in `GtkScrolledWindow`) |
| `Picker` | `SwiftUI.Picker` | Compose `DropdownMenu` | `ComboBox` | `GtkDropDown` / `AdwComboRow` |
| `Slider` | `SwiftUI.Slider` | Compose `Slider` | `Slider` | `GtkScale` |
| `ProgressView` | `SwiftUI.ProgressView` | Compose `Circular/LinearProgressIndicator` | `ProgressRing` / `ProgressBar` | `GtkSpinner` / `GtkProgressBar` |
| `Image(systemName:)` | SF Symbols | Material Icons | `FontIcon` (bundled Fluent UI System Icons; Segoe Fluent Icons fallback) | `GtkImage` (Freedesktop / Adwaita icon theme) |
| `Label` | `SwiftUI.Label` | Compose `Row(Icon, Text)` | `StackPanel(FontIcon, TextBlock)` | `GtkBox(GtkImage, GtkLabel)` |
| `Divider` | `SwiftUI.Divider` | Compose `HorizontalDivider` | `Border` (`DividerStrokeColorDefaultBrush`) | `GtkSeparator` |
| `Link` | `SwiftUI.Link` | Compose `ClickableText` | `HyperlinkButton` | `GtkLinkButton` |
| `Menu` | `SwiftUI.Menu` | Compose `DropdownMenu` | `DropDownButton` + `MenuFlyout` | `GtkMenuButton` + `GMenuModel` |

## Layout & Containers

| SwiftUI | Windows (`TepWinUI` — WinUI 3) | Linux (`TepGTK` — GTK4 + libadwaita) |
| :--- | :--- | :--- |
| `VStack` | `TepStackLayoutPanel` (vertical; SwiftUI flexible-length distribution) | `GtkBox(GTK_ORIENTATION_VERTICAL)` / custom `GtkLayoutManager` |
| `HStack` | `TepStackLayoutPanel` (horizontal) | `GtkBox(GTK_ORIENTATION_HORIZONTAL)` / custom `GtkLayoutManager` |
| `ZStack` | `Grid` (overlapping children) | `GtkOverlay` |
| `ScrollView` | `ScrollViewer` | `GtkScrolledWindow` |
| `List` | `ScrollViewer` with a vertical `StackPanel` of styled rows, long lists built as they scroll (selection highlight, stretched row buttons) | `GtkListBox` (`.boxed-list`) / `GtkListView` |
| `Section` | `ItemsRepeater` header/footer / `Expander` | `AdwPreferencesGroup` |
| `Form` | `ScrollViewer` + Fluent Settings cards | `AdwPreferencesPage` + `AdwPreferencesGroup` |
| `DisclosureGroup` | Full-width `Expander` | `GtkExpander` / `AdwExpanderRow` |
| `GroupBox` | `Border` (`CardBackgroundFillColorDefaultBrush`), as wide as its content or, when that fills, as its container | `GtkFrame` / `.card` CSS class |
| `Table` | Header + row `Grid`s with shared columns, selection and sorting (no virtualization yet) | `GtkColumnView` |
| `Spacer` | Flexible child of `TepStackLayoutPanel` | `hexpand` / `vexpand` + `StackLayoutEngine` |

## Adaptive Navigation, Scenes & Desktop Chrome

| SwiftUI | Windows (`TepWinUI` — WinUI 3) | Linux (`TepGTK` — GTK4 + libadwaita) |
| :--- | :--- | :--- |
| `WindowGroup` | `Microsoft.UI.Xaml.Window` (multi-window capable) | `AdwApplicationWindow` |
| `Settings` | Secondary `Window` with Settings `NavigationView` | `AdwPreferencesDialog` / `AdwPreferencesWindow` |
| `NavigationSplitView` | `NavigationView` (`PaneDisplayMode.Left`, 240px sidebar, column titles in the pane header) | `AdwNavigationSplitView` (collapses adaptively via `AdwBreakpoint`) |
| `NavigationStack` | Stack with a title row (Back button + `.navigationTitle`); the top screen fills the column | `AdwNavigationView` + `AdwNavigationPage` |
| `TabView` | `NavigationView`: left sidebar from 720px, top tab bar when narrower | `AdwViewStack` + `AdwViewSwitcher` / `AdwViewSwitcherBar` |
| `.toolbar` | Command row above the view (leading / principal / trailing by placement) + bottom bar | `AdwHeaderBar` |
| `.commands` / `CommandGroup` | `MenuBar` above the content: `MenuBarItem` per menu (groups in File/Edit/View/Window/Help), `MenuFlyoutItem` / `ToggleMenuFlyoutItem` / submenus, shortcuts as `KeyboardAccelerator` | `GMenu` (`GtkPopoverMenuBar` / app menu) |
| `.keyboardShortcut` | `KeyboardAccelerator` | `GtkShortcutController` / `gtk_application_set_accels_for_action` |
| `.sheet` | `ContentDialog` / modal `Window` | `AdwDialog` |
| `.alert` / `.confirmationDialog` | `ContentDialog` | `AdwAlertDialog` |
| `.popover` | `Flyout` | `GtkPopover` |
| `.searchable` | `AutoSuggestBox` above the content | `GtkSearchBar` + `GtkSearchEntry` |
| `.contextMenu` | `UIElement.ContextFlyout` (`MenuFlyout`) | `GtkPopoverMenu` (right-click `GtkGestureClick`) |
| `.help` | `ToolTipService.SetToolTip` | `gtk_widget_set_tooltip_text` |

## Modifiers & Styling

| SwiftUI Modifier | Windows (`TepWinUI`) | Linux (`TepGTK`) |
| :--- | :--- | :--- |
| `.padding(...)` | `FrameworkElement.Margin` / `Border.Padding` | `margin-*` / CSS `padding` |
| `.frame(...)` | `Width`, `Height`, `MinWidth`, `MaxWidth`, `HorizontalAlignment`, `VerticalAlignment` | `size-request` + `StackLayoutEngine` |
| `.font(...)` | `FontSize`, `FontWeight`, `FontFamily` (Fluent Type Ramp) | CSS classes (`.title-1`, `.title-2`, `.heading`, `.caption`) / Pango attributes |
| `.foregroundStyle(...)` | `Foreground` (`SolidColorBrush`) | CSS `color` |
| `.background(...)` | `Background` (`SolidColorBrush`) / `Border` wrapper | CSS `background-color` |
| `.opacity(...)` | `UIElement.Opacity` | `gtk_widget_set_opacity` |
| `.disabled(...)` | `Control.IsEnabled = !disabled` | `gtk_widget_set_sensitive(..., !disabled)` |
| `.clipShape(...)` | `Border.CornerRadius` / `UIElement.Clip` | CSS `border-radius` + `overflow: hidden` |
| `.accessibilityLabel(...)` | `AutomationProperties.SetName` | `gtk_accessible_update_property(GTK_ACCESSIBLE_PROPERTY_LABEL)` |
