# Platform Control & Modifier Mapping Matrix

StrataUI maps SwiftUI's semantic views and modifiers onto each platform's authentic native toolkit.

## Core Views & Controls

| SwiftUI | Apple (iOS/macOS) | Android (Skip) | Windows (`StrataWinUI` — WinUI 3) | Linux (`StrataGTK` — GTK4 + libadwaita) |
| :--- | :--- | :--- | :--- | :--- |
| `Text` | `SwiftUI.Text` | Compose `Text` | `TextBlock` | `GtkLabel` |
| `Button` | `SwiftUI.Button` | Compose `Button` | `Button` (`AccentButtonStyle` for `.borderedProminent`) | `GtkButton` (`.suggested-action` / `.destructive-action`) |
| `Toggle` | `SwiftUI.Toggle` | Compose `Switch` | `ToggleSwitch` (or `CheckBox` for `.checkbox`) | `GtkSwitch` / `AdwSwitchRow` / `GtkCheckButton` |
| `TextField` | `SwiftUI.TextField` | Compose `OutlinedTextField` | `TextBox` | `GtkEntry` / `AdwEntryRow` |
| `SecureField` | `SwiftUI.SecureField` | Compose `OutlinedTextField` | `PasswordBox` | `GtkPasswordEntry` / `AdwPasswordEntryRow` |
| `TextEditor` | `SwiftUI.TextEditor` | Compose `BasicTextField` | `TextBox` (`AcceptsReturn = true`) | `GtkTextView` (in `GtkScrolledWindow`) |
| `Picker` | `SwiftUI.Picker` | Compose `DropdownMenu` | `ComboBox` / `RadioButtons` | `GtkDropDown` / `AdwComboRow` |
| `Slider` | `SwiftUI.Slider` | Compose `Slider` | `Slider` | `GtkScale` |
| `ProgressView` | `SwiftUI.ProgressView` | Compose `Circular/LinearProgressIndicator` | `ProgressRing` / `ProgressBar` | `GtkSpinner` / `GtkProgressBar` |
| `Image(systemName:)` | SF Symbols | Material Icons | `FontIcon` (Segoe Fluent Icons) | `GtkImage` (Freedesktop / Adwaita icon theme) |
| `Label` | `SwiftUI.Label` | Compose `Row(Icon, Text)` | `StackPanel(FontIcon, TextBlock)` | `GtkBox(GtkImage, GtkLabel)` |
| `Divider` | `SwiftUI.Divider` | Compose `HorizontalDivider` | `Border` / `MenuFlyoutSeparator` | `GtkSeparator` |
| `Link` | `SwiftUI.Link` | Compose `ClickableText` | `HyperlinkButton` | `GtkLinkButton` |
| `Menu` | `SwiftUI.Menu` | Compose `DropdownMenu` | `DropDownButton` + `MenuFlyout` | `GtkMenuButton` + `GMenuModel` |

## Layout & Containers

| SwiftUI | Windows (`StrataWinUI` — WinUI 3) | Linux (`StrataGTK` — GTK4 + libadwaita) |
| :--- | :--- | :--- |
| `VStack` | Custom `SkipStackPanel` (or `StackPanel(Orientation.Vertical)`) | `GtkBox(GTK_ORIENTATION_VERTICAL)` / custom `GtkLayoutManager` |
| `HStack` | Custom `SkipStackPanel` (or `StackPanel(Orientation.Horizontal)`) | `GtkBox(GTK_ORIENTATION_HORIZONTAL)` / custom `GtkLayoutManager` |
| `ZStack` | `Grid` (overlapping children) | `GtkOverlay` |
| `ScrollView` | `ScrollViewer` | `GtkScrolledWindow` |
| `List` | `ListView` / `ItemsRepeater` | `GtkListBox` (`.boxed-list`) / `GtkListView` |
| `Section` | `ItemsRepeater` header/footer / `Expander` | `AdwPreferencesGroup` |
| `Form` | `ScrollViewer` + Fluent Settings cards | `AdwPreferencesPage` + `AdwPreferencesGroup` |
| `DisclosureGroup` | `Expander` | `GtkExpander` / `AdwExpanderRow` |
| `GroupBox` | `Border` (`CardBackgroundFillColorDefaultBrush`) | `GtkFrame` / `.card` CSS class |
| `Table` | `CommunityToolkit.WinUI.UI.Controls.DataGrid` / custom `ItemsRepeater` | `GtkColumnView` |
| `Spacer` | Flexible layout weight in `StackLayoutEngine` | `hexpand` / `vexpand` + `StackLayoutEngine` |

## Adaptive Navigation, Scenes & Desktop Chrome

| SwiftUI | Windows (`StrataWinUI` — WinUI 3) | Linux (`StrataGTK` — GTK4 + libadwaita) |
| :--- | :--- | :--- |
| `WindowGroup` | `Microsoft.UI.Xaml.Window` (multi-window capable) | `AdwApplicationWindow` |
| `Settings` | Secondary `Window` with Settings `NavigationView` | `AdwPreferencesDialog` / `AdwPreferencesWindow` |
| `NavigationSplitView` | `NavigationView` (`PaneDisplayMode.Auto` — adaptive sidebar ↔ top/overlay) | `AdwNavigationSplitView` (collapses adaptively via `AdwBreakpoint`) |
| `NavigationStack` | `Frame` + `BreadcrumbBar` / back button | `AdwNavigationView` + `AdwNavigationPage` |
| `TabView` | `TabView` / `NavigationView(Top)` | `AdwViewStack` + `AdwViewSwitcher` / `AdwViewSwitcherBar` |
| `.toolbar` | `CommandBar` / TitleBar content | `AdwHeaderBar` |
| `.commands` / `CommandGroup` | `MenuBar` + `MenuBarItem` + `MenuFlyoutItem` | `GMenu` (`GtkPopoverMenuBar` / app menu) |
| `.keyboardShortcut` | `KeyboardAccelerator` | `GtkShortcutController` / `gtk_application_set_accels_for_action` |
| `.sheet` | `ContentDialog` / modal `Window` | `AdwDialog` |
| `.alert` / `.confirmationDialog` | `ContentDialog` | `AdwAlertDialog` |
| `.popover` | `Flyout` / `TeachingTip` | `GtkPopover` |
| `.searchable` | `AutoSuggestBox` in TitleBar / `NavigationView` | `GtkSearchBar` + `GtkSearchEntry` |
| `.contextMenu` | `UIElement.ContextFlyout` (`MenuFlyout`) | `GtkPopoverMenu` (right-click `GtkGestureClick`) |
| `.help` | `ToolTipService.SetToolTip` | `gtk_widget_set_tooltip_text` |

## Modifiers & Styling

| SwiftUI Modifier | Windows (`StrataWinUI`) | Linux (`StrataGTK`) |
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
