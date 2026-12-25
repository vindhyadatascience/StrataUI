# Platform Control & Modifier Mapping Matrix

TepUI maps SwiftUI's semantic views, layouts, navigation chrome, and modifiers onto each platform's authentic native toolkit.

This page says which native control each view maps to. [docs/conformance/COMPATIBILITY_MATRIX.md](conformance/COMPATIBILITY_MATRIX.md) says which of them are tested, and [docs/conformance](conformance/README.md) what they are tested for. Platform-specific implementation details live in [Sources/TepAndroid/README.md](../Sources/TepAndroid/README.md), [Sources/TepWinUI/README.md](../Sources/TepWinUI/README.md), and [Sources/TepGTK/README.md](../Sources/TepGTK/README.md).

## Core Views & Controls

| SwiftUI | Apple (iOS/macOS) | Android (`TepAndroid` — Compose M3) | Windows (`TepWinUI` — WinUI 3) | Linux (`TepGTK` — GTK4 + libadwaita) |
| :--- | :--- | :--- | :--- | :--- |
| `Text` | `SwiftUI.Text` | Compose `Text` (M3 `Typography` scale + `tnum` fontFeatureSettings) | `TextBlock` | `GtkLabel` (Adwaita `.title-1`–`.title-4`, `.heading`, `.body`, `.caption`, `.numeric`, `.dimmed`) |
| `Button` | `SwiftUI.Button` | `Button` / `FilledTonalButton` / `OutlinedButton` / `TextButton` (`48dp` min touch target, destructive error colors) | `Button` (`AccentButtonStyle` for `.borderedProminent`; critical brush for `.destructive`) | `GtkButton` (`.suggested-action`, `.destructive-action`, `.flat`) |
| `Toggle` | `SwiftUI.Toggle` | Label + `Switch`, `Checkbox`, or `FilterChip` (`.button` style), `48dp` TalkBack row | Label + `ToggleSwitch`, `CheckBox` (`.checkbox`), or `ToggleButton` (`.button`) | `GtkSwitch` row, `GtkCheckButton` (`.checkbox`), or `GtkToggleButton` (`.button`) |
| `TextField` | `SwiftUI.TextField` | `OutlinedTextField` / `BasicTextField` (`.plain`) with `imeAction` submit | `TextBox` (plain or bordered) | `GtkEntry` (`.flat` for `.plain`) |
| `SecureField` | `SwiftUI.SecureField` | `OutlinedTextField` (`PasswordVisualTransformation`) | `PasswordBox` | `GtkPasswordEntry` (with peek icon) |
| `TextEditor` | `SwiftUI.TextEditor` | Multi-line `OutlinedTextField` | `TextBox` (`AcceptsReturn = true`), `RichEditBox` for an `AttributedString` or below `.findNavigator` | `GtkTextView` inside framed `GtkScrolledWindow` |
| `Picker` | `SwiftUI.Picker` | `ExposedDropdownMenuBox`, `SingleChoiceSegmentedButtonRow` (`.segmented`), or `RadioButton` column (`.inline`) | `ComboBox`, `SelectorBar` (`.segmented`), or `RadioButtons` (`.inline`) | `GtkDropDown`, `AdwToggleGroup` (`.segmented`; linked `GtkToggleButton` fallback on libadwaita 1.5), or radio `GtkCheckButton` box (`.inline`) |
| `DatePicker` | `SwiftUI.DatePicker` | `DatePickerDialog` + `TimePicker` dialog pill triggers | `CalendarDatePicker` / `TimePicker` | `GtkMenuButton` popover with `GtkCalendar` + hour/minute `GtkSpinButton` |
| `ColorPicker` | `SwiftUI.ColorPicker` | Swatch button + M3 color palette dialog | `ColorPicker` flyout swatch | `GtkColorDialogButton` |
| `Slider` / `Stepper` | `SwiftUI.Slider` / `Stepper` | Compose M3 `Slider` / `48dp` `-`/`+` `FilledTonalIconButton` stepper | `Slider` / `NumberBox` | `GtkScale` / `GtkSpinButton` row |
| `ProgressView` / `Gauge` | `SwiftUI.ProgressView` / `Gauge` | `LinearProgressIndicator` / `CircularProgressIndicator` | `ProgressBar` / `ProgressRing` | `GtkProgressBar` / `GtkSpinner` / `GtkLevelBar` |
| `Image(systemName:)` | SF Symbols | Bundled Material Symbols / Vector icons (`SemanticSymbol`) | `FontIcon` (bundled Fluent UI System Icons, 378+ symbols; Segoe fallback) | `GtkImage` (Freedesktop / Adwaita icon theme with verified fallback table) |
| `Image` (raster / `Data` / `CGImage`) | `SwiftUI.Image` | `Image` (`BitmapPainter`, `ContentScale.Fit` / `Crop`) | `Image` (`Stretch.Uniform` / `UniformToFill`) | `GtkPicture` (`GTK_CONTENT_FIT_CONTAIN` / `COVER`) |
| `Label` / `Link` / `Menu` | Native SwiftUI | `Row(Icon, Text)` / `TextButton` + `openURL` / `DropdownMenu` | `StackPanel(FontIcon, TextBlock)` / `HyperlinkButton` / `DropDownButton` + `MenuFlyout` | `GtkBox(GtkImage, GtkLabel)` / `GtkLinkButton` / `GtkMenuButton` + `GtkPopover` |
| `Canvas` / `Charts` (`TepCharts`) | CoreGraphics / Swift Charts | Compose `Canvas` (`drawPath`, gradients, curves, arcs, `drawText`, `.clipToBounds()`) | Win2D / XAML `Canvas` vector shapes, gradients & text | `GtkDrawingArea` (Dark-Mode-aware Cairo + PangoCairo vector/text renderer) |
| `WebView` (`TepWebKit`) | `WKWebView` | `android.webkit.WebView` (`AndroidView`) | `WebView2` | `WebKitWebView` (WebKitGTK via `dlopen`) |
| `VideoPlayer` (`TepAVKit`) | `AVPlayerViewController` | `android.widget.VideoView` (`AndroidView`) | `MediaPlayerElement` | `GtkVideo` |
| `ContentUnavailableView` | `SwiftUI.ContentUnavailableView` | Centered icon, M3 typography title/description & actions | Centered symbol, title, description & actions | `AdwStatusPage` |
| `Divider` | `SwiftUI.Divider` | `HorizontalDivider` / `VerticalDivider` | `Border` (`DividerStrokeColorDefaultBrush`) | `GtkSeparator` (auto-oriented vertical in `HStack`, horizontal in `VStack`) |

## Layout & Containers

| SwiftUI | Android (`TepAndroid` — Compose M3) | Windows (`TepWinUI` — WinUI 3) | Linux (`TepGTK` — GTK4 + libadwaita) |
| :--- | :--- | :--- | :--- |
| `VStack` / `HStack` / `ZStack` | `Column` / `Row` (with `.layoutPriority` weights) / `Box` | `TepStackLayoutPanel` (SwiftUI flexible-length distribution) / `Grid` | `GtkBox` (vertical/horizontal) / `GtkOverlay` |
| `Grid` / `LazyVGrid` / `LazyHGrid` | Multi-column `Column`/`Row` & `LazyVerticalGrid` / `LazyHorizontalGrid` | `Grid` with shared columns & `TepLazyGridPanel` (flexible/adaptive/fixed) | `GtkGrid` |
| `ScrollView` / `ScrollViewReader` | `verticalScroll` / `horizontalScroll` + programmatic `scrollTo` | `ScrollViewer` + `ChangeView` | `GtkScrolledWindow` |
| `List` / `Form` / `Section` | M3 `Surface` / `Card` inset rows + `ListItem` headers/footers | Styled row `StackPanel` + Fluent Settings cards + section headers | `GtkListBox` (`.boxed-list` / `.navigation-sidebar`), `AdwClamp` `Form`, `AdwPreferencesGroup` `Section` |
| `Table` | Header + sortable/selectable row table with keyboard arrow navigation | Header + virtualized scrolling row window, selection, sorting, column widths & column menu | `GtkBox` + horizontal `GtkSizeGroup` columns, sorting, selection, keyboard navigation & column visibility menu |
| `DisclosureGroup` / `OutlineGroup` | Expandable M3 header + animated content tree | Full-width `Expander` / nested disclosure tree | `GtkExpander` (supports custom header widgets) |
| `GroupBox` | M3 `ElevatedCard` / `OutlinedCard` with label | `Border` (`CardBackgroundFillColorDefaultBrush`), as wide as its content or, when that fills, as its container | `.card` `GtkBox` (`.tepui-group-box`) with `.heading` or custom label |
| `Spacer` / `GeometryReader` / `ViewThatFits` | `Spacer(Modifier.weight(1f))` + live `BoxWithConstraints` `viewportSize` sync | Flexible child of `TepStackLayoutPanel` + live resize `viewportSize` | `hexpand` / `vexpand` + `StackLayoutEngine` + `viewportSize` |
| `HSplitView` / `VSplitView` | Weighted split `Row` / `Column` with divider | Side-by-side / stacked `Grid` with splitter | `GtkPaned` |

## Adaptive Navigation, Scenes & Chrome

| SwiftUI | Android (`TepAndroid` — Compose M3) | Windows (`TepWinUI` — WinUI 3) | Linux (`TepGTK` — GTK4 + libadwaita) |
| :--- | :--- | :--- | :--- |
| `WindowGroup` / `Window` / `Settings` | `ComponentActivity` + `TepComposeHost` (edge-to-edge) | `TepWinUIWindow` (`MicaBackdrop`, multi-window via `openWindow`) | `AdwApplicationWindow` (unified CSD headerbar, multi-window via `openWindow`) |
| `NavigationSplitView` | Adaptive: one column at a time on phones, starting with the sidebar (`preferredCompactColumn` is honored); 2-column or 3-column tonal panes on tablets/landscape/Android Desktop | `NavigationView` (`PaneDisplayMode.Left`, 240px sidebar, column titles) | `AdwNavigationSplitView` (collapses adaptively; auto `.navigation-sidebar` styling) |
| `NavigationStack` | Hoisted M3 `TopAppBar` with back button + navigation stack transitions | Title row with Back button; top screen fills column | `AdwToolbarView` + `AdwHeaderBar` (`AdwWindowTitle`) + Back button |
| `TabView` / `Tab` / `TabSection` | Adaptive M3: `NavigationBar` (compact), `NavigationRail` (medium/landscape), `PermanentNavigationDrawer` (expanded desktop, and from 840dp for `.sidebarAdaptable`), with section titles, actions and the sidebar's header, footer and bottom bar | `NavigationView` (left sidebar `>= 720px`, top bar below; `.tabBarOnly`/`.page` always top) | Sidebar `GtkListBox(.navigation-sidebar)` with badge pills, section titles, actions, header, footer and bottom bar, or top `AdwViewSwitcher` + `AdwViewStack` |
| `.toolbar` / `ToolbarItem` | Hoisted into ancestor `TopAppBar` / `BottomAppBar` (no duplicate bars) | Command row above content (leading/principal/trailing) + bottom bar | Hoisted into ancestor `AdwHeaderBar` (or standalone `AdwToolbarView` top/bottom bars) |
| `.commands` / `CommandGroup` | Hardware shortcut dispatch + menu bar on desktop viewports | Native `MenuBar` (`MenuBarItem`, `MenuFlyoutItem`, `ToggleMenuFlyoutItem`, `KeyboardAccelerator`) | Horizontal `.menubar` `GtkMenuButton` bar + `GtkShortcutController` |
| `.sheet` / `.fullScreenCover` | `ModalBottomSheet` (bounded dialog on wide viewports) / full-screen modal `Dialog` | `ContentDialog` / modal `Window` | `AdwDialog` (with managed headerbar chrome) |
| `.alert` / `.confirmationDialog` | M3 `AlertDialog` / action sheet `ModalBottomSheet` | `ContentDialog` | `AdwAlertDialog` |
| `.popover` / `.contextMenu` | `DropdownMenu` anchored to trigger (long-press / right-click) | `Flyout` / `UIElement.ContextFlyout` | `GtkPopover` / right-click `GtkGestureClick` popover |
| `.inspector` | Side tonal sheet (`>= 600dp`) or `ModalBottomSheet` (compact) | Trailing split pane | `AdwOverlaySplitView` (`GTK_PACK_END`) |
| `.onMove`, `.reorderable()` with `.reorderContainer` | Long press, then drag. The place it goes to has an outline | Drag (not checked yet) | Drag, with a picture of the row and an outline at the place it goes to |
| `.swipeActions` | M3 `SwipeToDismissBox` with leading/trailing action buttons | Trailing/leading hover action row | Hover-revealed flat `GtkRevealer` action buttons |
| `.searchable` | M3 `SearchBar` / `DockedSearchBar` (`\.isSearching` / `\.dismissSearch`) | `AutoSuggestBox` above content | `GtkSearchEntry` bar above content |
| `.fileImporter` / `.fileExporter` / `DocumentGroup` | The system's document picker (`ACTION_OPEN_DOCUMENT` / `ACTION_CREATE_DOCUMENT`). The URL is of a private copy; saving a document writes it back. An importer for files and folders asks for files, as the system has no dialog for both, nor has Linux. A folder (`ACTION_OPEN_DOCUMENT_TREE`) is copied with all that is in it; changes to the copy are not written back. `PhotosPicker` uses the system's photo picker | Not yet: they fail with `FileDialogError.noHandlerConfigured` | `GtkFileDialog` (portal-ready in Flatpak) |
| `ShareLink` | `Intent.ACTION_SEND` hook | Share hook | Share hook |

## Modifiers, Effects & Events

| SwiftUI Modifier | Android (`TepAndroid`) | Windows (`TepWinUI`) | Linux (`TepGTK`) |
| :--- | :--- | :--- | :--- |
| `.padding(...)` / `.frame(...)` | `Modifier.padding` / `width` / `height` / `sizeIn` / `fillMaxWidth` | `Margin` / `Padding` / `Width` / `Height` / `MinWidth` / `MaxWidth` / alignments | `margin-*` / CSS `padding` / `size-request` + `StackLayoutEngine` |
| `.font(...)` | M3 `MaterialTheme.typography` semantic styles + explicit sizes/weights/monospace | `FontSize`, `FontWeight`, `FontFamily` (Fluent Type Ramp / Cascadia Mono) | Adwaita CSS typography classes (`.title-1`–`.title-4`, `.heading`, `.body`, `.caption`, `.monospace`, `.numeric`) |
| `.foregroundStyle` / `.background` / `.tint` | M3 `colorScheme` tokens (`onSurface`, `onSurfaceVariant`, `primary`, `surfaceContainer*`) | Fluent theme brushes (`theme:<BrushKey>`) + lightweight accent resources | Libadwaita named colors (`@window_fg_color`, `@window_bg_color`, `@accent_color`, `@accent_bg_color`, `@card_bg_color`) |
| `.opacity` / `.blur` / `.glassEffect` / `.shadow` | `Modifier.alpha` / `Modifier.blur` / translucent M3 surface / `Modifier.shadow` | `UIElement.Opacity` / blur & translucent surface / shadow | `gtk_widget_set_opacity` / CSS `filter: blur(...)` / translucent surface / `box-shadow` |
| `.scaleEffect` / `.rotationEffect` / `.offset` | `Modifier.graphicsLayer` + `Modifier.offset` | `RenderTransform` (`CompositeTransform`) | CSS `transform` |
| `.clipShape` / `.cornerRadius` / `.border` | `Modifier.clip(RoundedCornerShape / CircleShape)` + `Modifier.border` | `CornerRadius` / `BorderBrush` / `UIElement.Clip` | CSS `border-radius`, `border`, `overflow: hidden` |
| `withAnimation` / `.animation` | Frames from TepCore, the same everywhere (see `docs/conformance/animation.md`) | Frames from TepCore, the same everywhere (see `docs/conformance/animation.md`) | Frames from TepCore, the same everywhere (see `docs/conformance/animation.md`) |
| `.transition`, views that others move | Compose `Animatable` + `animateContentSize` | Implicit composition animations | CSS `transition:` |
| `DragGesture` / `MagnificationGesture` / `.onLongPressGesture` / `.onKeyPress` | `pointerInput` drag/pinch/long-press + `onPreviewKeyEvent` | Pointer drag/manipulation, a left button or finger that stays down (`TepLongPressHost`) + `KeyDown` | `GtkGestureDrag` / `GtkGestureZoom` / `GtkGestureLongPress` / `GtkEventControllerKey` |
| `.onGeometryChange` | Laid-out `onGloballyPositioned` hook (`setGeometryChanged`) | `SizeChanged` → `sizeChanged` wire event (`setGeometryChanged`) | `DesktopBackend.setGeometryChanged` hook |
| `.accessibilityLabel` / `.accessibilityValue` / `.accessibilityHidden` | Compose `Modifier.semantics` (`contentDescription`, `stateDescription`, `invisibleToUser`) | `AutomationProperties.SetName` / `AccessibilityView` | `GtkAccessible` label/description/value properties |
