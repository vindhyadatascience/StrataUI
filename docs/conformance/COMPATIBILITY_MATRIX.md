# What works where

<!-- Written by Tools/compatibility/scorecard.py from Tools/compatibility/evidence.txt. Edit that file, not this one. -->

This looks at 165 parts of SwiftUI. Each claim below names a check, and CI fails if that check didn't run or didn't pass.

- **✅ works**: a check uses it and sees the effect, such as a result, a measured place or a changed native control.
- **🟡 shown**: a check only sees that it appears. It may not behave as in SwiftUI.
- **untested**: no check covers it. Most of these are implemented; nothing here says that they work.

A ✅ means that the main use is checked, not every option. **Shared logic** is the Swift code that every platform uses, tested without a native toolkit. Apple platforms aren't listed, since apps use Apple's own SwiftUI there.

## Totals

| | ✅ works | 🟡 shown | untested |
| --- | ---: | ---: | ---: |
| Shared logic | 119 | 6 | 40 |
| Linux | 90 | 47 | 28 |
| Windows | 91 | 32 | 42 |
| Android | 142 | 13 | 10 |

On Android most checks use the real Compose toolkit with a stand-in for the Swift side; those marked `device` in `evidence.txt` run a release app with the real Swift library on emulators.

## Known gaps

| | Where | What |
| --- | --- | --- |
| `DocumentGroup` | Windows | shows one document at a time (strata-ogi) |
| `DocumentGroup` | Android | shows one document at a time (strata-ogi) |
| `DocumentGroup` | Windows | closing the window doesn't ask to save (strata-ogi) |
| `DocumentGroup` | Windows | can't open or save, for lack of file dialogs (strata-33m) |
| `ScenePhase` | Windows | always .active (strata-czz) |
| `@SceneStorage` | Windows | lost when the app quits (strata-0dt) |
| `@FocusedValue` | all | a value is there even when its view has no focus (strata-y3n) |
| `@FocusedBinding` | all | a value is there even when its view has no focus (strata-y3n) |
| `ZStack` | all | a view put before the others replaces the native views behind it (state is kept) |
| `List` | Linux | End and Page Down can't reach rows that aren't built yet |
| `ScrollView` | all | .defaultScrollAnchor doesn't move content that is shorter than the view (strata-7vc) |
| `Form` | all | forms are always grouped: .formStyle(.columns) looks the same |
| `Tab / TabSection` | all | people can't reorder or hide tabs themselves |
| `Menu` | Windows | .buttonStyle(.borderedProminent) changes nothing for menus |
| `.fileImporter / .fileExporter` | Windows | always fails, for lack of file dialogs (strata-33m) |
| `.fileImporter / .fileExporter` | Android | can't choose a folder (strata-05p) |
| `ShareLink` | Linux | does nothing (strata-as2) |
| `ShareLink` | Windows | does nothing (strata-as2) |
| `Text` | Windows | parts of a text all look the same, and links in it can't be pressed (strata-akh.23) |
| `Text` | Windows | .minimumScaleFactor changes nothing (strata-roi.9) |
| `Image` | Linux | images over 256 points shrink when they don't fit |
| `.transition / AnyTransition` | Linux | only fades (strata-8st) |
| `.transition / AnyTransition` | Windows | moves and offsets only fade (strata-8st) |
| `.transition / AnyTransition` | Android | views that go away do so at once (strata-8st) |
| `.visualEffect / .scrollTransition` | all | .scrollTransition does nothing (strata-auz) |
| `ImageRenderer` | all | the image is blank (strata-q94) |
| `.clipShape / .cornerRadius` | all | an app's own shape doesn't clip (strata-4tg) |
| `.clipShape / .cornerRadius` | Linux | Circle() clips to a pill unless the view is square (strata-4tg) |
| `.clipShape / .cornerRadius` | Windows | Circle() clips to a pill unless the view is square (strata-4tg) |
| `.accessibilityLabel / Hint / Value / Hidden` | Linux | .accessibilityElement(children: .combine) and .accessibilitySortPriority have no effect (strata-akh.15) |
| `.accessibilityLabel / Hint / Value / Hidden` | Windows | .accessibilityElement(children: .combine) and .accessibilitySortPriority have no effect (strata-akh.15) |
| `.accessibilityLabel / Hint / Value / Hidden` | all | .accessibilityFocused, .accessibilityRotor and .accessibilityRepresentation have no effect (strata-akh.15) |

Modifiers that TepUI accepts but ignores say so once in the console of a debug build.

## Do existing apps compile?

Unchanged source of 14 sample and open-source apps, compiled on Linux on 2026-12-22 (commit 2553017): **6 of 14 compile completely**, and 301 of 448 files have no errors. Compiling says nothing about how an app looks or behaves.

Files that import something TepUI has no replacement for are left out, and count as not compiling.

| App | Files without errors | Left out, for importing |
| --- | ---: | --- |
| ComposingCustomLayouts (Apple) | 12 of 12 |  |
| FocusCookbook (Apple) | 20 of 20 |  |
| NavigationCookbook (Apple) | 19 of 21 |  |
| BuildingAGreatMacApp / GardenApp (Apple) | 22 of 22 |  |
| ManagingModelData (Apple) | 8 of 8 |  |
| FoodTruckKit (Apple) | 19 of 30 | `CoreLocation`, `AuthenticationServices` |
| DestinationVideo (Apple) | 12 of 45 | `RealityKit`, `GroupActivities`, `AVFoundation`, `Studio`, `CoreMedia` |
| Landmarks Liquid Glass (Apple) | 7 of 37 | `MapKit`, `CoreLocation` |
| TodoListMVVM (SwiftfulThinking) | 7 of 7 |  |
| HackerNews (matteom) | 5 of 5 |  |
| NavMultiplatform (tunds) | 10 of 32 | `UserNotifications`, `FirebaseMessaging`, `FirebaseCore`, `MapKit`, `CoreLocation` |
| GithubUsers (meetAhmed) | 18 of 19 |  |
| Basic-Car-Maintenance (mikaelacaron) | 12 of 47 | `FirebaseFirestore`, `TipKit`, `FirebaseAuth`, `PDFKit`, `AuthenticationServices`, `FirebaseAnalytics`, `FirebaseCore`, `WidgetKit` … |
| NativeAppTemplate-Free-iOS | 130 of 143 | `TipKit`, `Security`, `Network` |

## Everything

### App & Scenes

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `App` | ✅ works | ✅ works | untested | ✅ works |
| `WindowGroup` | ✅ works | ✅ works | untested | ✅ works |
| `Settings` | ✅ works | ✅ works | untested | ✅ works |
| `DocumentGroup` | ✅ works | ✅ works | 🟡 shown (gap) | untested (gap) |
| `Window` | ✅ works | 🟡 shown | 🟡 shown | ✅ works |
| `MenuBarExtra` | 🟡 shown | untested | untested | untested |
| `Commands` | ✅ works | ✅ works | ✅ works | ✅ works |
| `CommandMenu` | ✅ works | ✅ works | ✅ works | ✅ works |
| `CommandGroup` | ✅ works | untested | ✅ works | ✅ works |
| `SidebarCommands` | ✅ works | ✅ works | untested | untested |
| `ScenePhase` | ✅ works | 🟡 shown | untested (gap) | ✅ works |
| `#Preview` | ✅ works | untested | untested | untested |

### State & Data Flow

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `@State` | ✅ works | ✅ works | ✅ works | ✅ works |
| `@Binding` | ✅ works | ✅ works | ✅ works | ✅ works |
| `@Environment` | ✅ works | ✅ works | ✅ works | ✅ works |
| `@Observable / @Bindable` | ✅ works | ✅ works | ✅ works | ✅ works |
| `@StateObject` | ✅ works | ✅ works | ✅ works | ✅ works |
| `@ObservedObject` | ✅ works | ✅ works | ✅ works | ✅ works |
| `@EnvironmentObject` | ✅ works | ✅ works | ✅ works | ✅ works |
| `@AppStorage` | ✅ works | untested | 🟡 shown | ✅ works |
| `@SceneStorage` | ✅ works | ✅ works | ✅ works (gap) | ✅ works |
| `@FocusState` | ✅ works | ✅ works | untested | ✅ works |
| `@FocusedValue` | ✅ works (gap) | 🟡 shown (gap) | 🟡 shown (gap) | ✅ works (gap) |
| `@FocusedBinding` | ✅ works (gap) | 🟡 shown (gap) | 🟡 shown (gap) | ✅ works (gap) |
| `@Namespace` | untested | 🟡 shown | 🟡 shown | ✅ works |
| `PreferenceKey` | ✅ works | 🟡 shown | 🟡 shown | ✅ works |
| `.task` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.onAppear` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.onDisappear` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.onChange` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.onReceive` | ✅ works | ✅ works | ✅ works | ✅ works |

### Layout & Geometry

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `VStack` | ✅ works | ✅ works | ✅ works | ✅ works |
| `HStack` | ✅ works | ✅ works | ✅ works | ✅ works |
| `ZStack` | ✅ works (gap) | ✅ works (gap) | ✅ works (gap) | ✅ works (gap) |
| `Spacer` | ✅ works | ✅ works | ✅ works | ✅ works |
| `Divider` | untested | 🟡 shown | ✅ works | ✅ works |
| `Grid` | untested | ✅ works | ✅ works | ✅ works |
| `GridRow` | untested | ✅ works | ✅ works | ✅ works |
| `LazyVGrid` | untested | ✅ works | ✅ works | ✅ works |
| `LazyHGrid` | untested | untested | untested | ✅ works |
| `LazyVStack` | ✅ works | untested | ✅ works | ✅ works |
| `LazyHStack` | untested | 🟡 shown | 🟡 shown | ✅ works |
| `GeometryReader` | ✅ works | ✅ works | 🟡 shown | ✅ works |
| `Layout` | ✅ works | ✅ works | ✅ works | ✅ works |
| `AnyLayout` | ✅ works | 🟡 shown | 🟡 shown | ✅ works |
| `ViewThatFits` | ✅ works | ✅ works | 🟡 shown | ✅ works |
| `CGAffineTransform` | untested | 🟡 shown | 🟡 shown | ✅ works |
| `.frame` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.padding` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.overlay` | ✅ works | untested | untested | ✅ works |
| `.background` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.aspectRatio` | ✅ works | untested | ✅ works | ✅ works |
| `.fixedSize` | untested | untested | untested | ✅ works |
| `.layoutPriority` | 🟡 shown | 🟡 shown | 🟡 shown | 🟡 shown |
| `.ignoresSafeArea` | 🟡 shown | untested | untested | ✅ works |
| `.containerRelativeFrame` | ✅ works | 🟡 shown | 🟡 shown | ✅ works |

### Structural Containers

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `List` | ✅ works | ✅ works (gap) | ✅ works | ✅ works |
| `ForEach` | ✅ works | ✅ works | untested | ✅ works |
| `ScrollView` | untested (gap) | ✅ works (gap) | ✅ works (gap) | ✅ works (gap) |
| `ScrollViewReader` | ✅ works | ✅ works | ✅ works | ✅ works |
| `Form` | untested (gap) | 🟡 shown (gap) | ✅ works (gap) | ✅ works (gap) |
| `Section` | ✅ works | 🟡 shown | ✅ works | ✅ works |
| `Group` | ✅ works | untested | untested | ✅ works |
| `GroupBox` | untested | 🟡 shown | ✅ works | 🟡 shown |
| `DisclosureGroup` | ✅ works | ✅ works | ✅ works | ✅ works |
| `OutlineGroup` | ✅ works | untested | untested | ✅ works |
| `Table` | ✅ works | ✅ works | ✅ works | ✅ works |
| `ContentUnavailableView` | untested | ✅ works | ✅ works | 🟡 shown |
| `HSplitView / VSplitView` | untested | 🟡 shown | 🟡 shown | 🟡 shown |
| `EditButton / .onDelete / .onMove` | untested | ✅ works | untested | ✅ works |

### Navigation & Chrome

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `NavigationStack` | ✅ works | ✅ works | ✅ works | ✅ works |
| `NavigationSplitView` | ✅ works | ✅ works | ✅ works | ✅ works |
| `NavigationView` | ✅ works | ✅ works | untested | ✅ works |
| `NavigationLink` | ✅ works | ✅ works | ✅ works | ✅ works |
| `NavigationPath` | ✅ works | untested | untested | ✅ works |
| `.navigationDestination` | ✅ works | untested | ✅ works | ✅ works |
| `.navigationTitle` | untested | ✅ works | ✅ works | ✅ works |
| `TabView` | ✅ works | ✅ works | ✅ works | ✅ works |
| `Tab / TabSection` | ✅ works (gap) | untested (gap) | untested (gap) | untested (gap) |
| `.toolbar` | untested | ✅ works | ✅ works | ✅ works |
| `ToolbarItem` | untested | ✅ works | ✅ works | ✅ works |
| `.searchable` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.inspector` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.refreshable` | ✅ works | untested | untested | ✅ works |
| `.swipeActions` | ✅ works | untested | untested | 🟡 shown |
| `.badge` | untested | ✅ works | ✅ works | 🟡 shown |

### Presentations & Menus

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `.sheet` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.fullScreenCover` | untested | ✅ works | ✅ works | ✅ works |
| `.popover` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.alert` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.confirmationDialog` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.contextMenu` | ✅ works | ✅ works | untested | ✅ works |
| `Menu` | ✅ works | 🟡 shown | 🟡 shown (gap) | ✅ works |
| `.fileImporter / .fileExporter` | ✅ works | ✅ works | untested (gap) | ✅ works (gap) |
| `ShareLink` | 🟡 shown | untested (gap) | untested (gap) | ✅ works |
| `@Environment(\.dismiss)` | ✅ works | ✅ works | ✅ works | ✅ works |

### Controls & Inputs

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `Text` | ✅ works | ✅ works | ✅ works (gap) | ✅ works |
| `Label` | ✅ works | untested | ✅ works | ✅ works |
| `Button` | untested | ✅ works | ✅ works | ✅ works |
| `Toggle` | untested | ✅ works | ✅ works | ✅ works |
| `TextField` | untested | ✅ works | ✅ works | ✅ works |
| `SecureField` | ✅ works | untested | untested | ✅ works |
| `TextEditor` | untested | ✅ works | ✅ works | ✅ works |
| `Picker` | ✅ works | ✅ works | ✅ works | ✅ works |
| `DatePicker` | ✅ works | 🟡 shown | untested | ✅ works |
| `ColorPicker` | ✅ works | ✅ works | untested | ✅ works |
| `Slider` | ✅ works | 🟡 shown | 🟡 shown | ✅ works |
| `Stepper` | ✅ works | 🟡 shown | untested | ✅ works |
| `ProgressView` | untested | ✅ works | ✅ works | 🟡 shown |
| `Gauge` | ✅ works | ✅ works | untested | 🟡 shown |
| `Link` | ✅ works | ✅ works | 🟡 shown | ✅ works |
| `MultiDatePicker` | ✅ works | 🟡 shown | 🟡 shown | ✅ works |
| `PasteButton` | ✅ works | untested | untested | ✅ works |
| `RenameButton` | ✅ works | ✅ works | ✅ works | ✅ works |

### Drawing, Media & Animation

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `Image` | ✅ works | ✅ works (gap) | ✅ works | ✅ works |
| `AsyncImage` | ✅ works | 🟡 shown | 🟡 shown | 🟡 shown |
| `Color` | untested | 🟡 shown | ✅ works | ✅ works |
| `Shape (Rect/Circle/Capsule/RoundedRect)` | ✅ works | 🟡 shown | ✅ works | ✅ works |
| `LinearGradient` | untested | 🟡 shown | ✅ works | ✅ works |
| `RadialGradient` | untested | 🟡 shown | ✅ works | ✅ works |
| `AngularGradient` | ✅ works | 🟡 shown | 🟡 shown | ✅ works |
| `MeshGradient` | ✅ works | 🟡 shown | 🟡 shown | ✅ works |
| `Canvas / GraphicsContext / Path` | ✅ works | 🟡 shown | ✅ works | ✅ works |
| `TimelineView` | ✅ works | 🟡 shown | 🟡 shown | ✅ works |
| `withAnimation / .animation` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.transition / AnyTransition` | 🟡 shown | 🟡 shown (gap) | 🟡 shown (gap) | ✅ works (gap) |
| `PhaseAnimator / KeyframeAnimator` | ✅ works | 🟡 shown | 🟡 shown | ✅ works |
| `.matchedGeometryEffect` | untested | 🟡 shown | 🟡 shown | ✅ works |
| `.visualEffect / .scrollTransition` | ✅ works (gap) | 🟡 shown (gap) | 🟡 shown (gap) | ✅ works (gap) |
| `ImageRenderer` | ✅ works (gap) | untested (gap) | untested (gap) | untested (gap) |

### Styling & Modifiers

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `.font / Font` | ✅ works | 🟡 shown | ✅ works | ✅ works |
| `.foregroundStyle / .foregroundColor` | untested | 🟡 shown | ✅ works | ✅ works |
| `.tint` | ✅ works | 🟡 shown | ✅ works | ✅ works |
| `.opacity` | ✅ works | 🟡 shown | ✅ works | ✅ works |
| `.clipShape / .cornerRadius` | ✅ works (gap) | untested (gap) | ✅ works (gap) | ✅ works (gap) |
| `.border` | 🟡 shown | untested | untested | ✅ works |
| `.shadow` | untested | 🟡 shown | ✅ works | ✅ works |
| `.buttonStyle / ButtonStyle` | ✅ works | untested | ✅ works | ✅ works |
| `.pickerStyle` | untested | ✅ works | ✅ works | ✅ works |
| `.textFieldStyle` | untested | ✅ works | ✅ works | untested |
| `.listStyle` | untested | ✅ works | ✅ works | untested |
| `.toggleStyle / ToggleStyle` | ✅ works | ✅ works | 🟡 shown | ✅ works |
| `.progressViewStyle / ProgressViewStyle` | untested | ✅ works | ✅ works | ✅ works |
| `.tabViewStyle` | ✅ works | ✅ works | ✅ works | ✅ works |
| `ViewModifier` | ✅ works | untested | untested | ✅ works |
| `Material (.ultraThinMaterial, etc.)` | untested | 🟡 shown | ✅ works | 🟡 shown |
| `.scaleEffect / .rotationEffect / .offset` | ✅ works | 🟡 shown | 🟡 shown | ✅ works |
| `.blur / .blendMode / .mask` | untested | 🟡 shown | 🟡 shown | 🟡 shown |
| `.glassEffect (Liquid Glass)` | untested | 🟡 shown | 🟡 shown | 🟡 shown |

### Accessibility, Input & Services

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `.accessibilityLabel / Hint / Value / Hidden` | ✅ works (gap) | ✅ works (gap) | ✅ works (gap) | ✅ works (gap) |
| `.onTapGesture` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.onLongPressGesture` | ✅ works | ✅ works | untested | ✅ works |
| `DragGesture / MagnificationGesture` | ✅ works | ✅ works | untested | ✅ works |
| `.onHover` | ✅ works | ✅ works | untested | ✅ works |
| `.onKeyPress / KeyPress` | ✅ works | ✅ works | untested | ✅ works |
| `.keyboardShortcut` | untested | ✅ works | ✅ works | ✅ works |
| `.draggable / .dropDestination` | ✅ works | 🟡 shown | ✅ works | 🟡 shown |
| `.help (Tooltip)` | untested | 🟡 shown | untested | ✅ works |
| `.disabled` | ✅ works | 🟡 shown | ✅ works | ✅ works |
| `.onSubmit` | ✅ works | untested | untested | ✅ works |
| `@Environment(\.openURL)` | ✅ works | ✅ works | untested | ✅ works |
| `@Environment(\.colorScheme)` | ✅ works | ✅ works | ✅ works | ✅ works |
| `@Environment(\.layoutDirection)` | ✅ works | ✅ works | untested | ✅ works |
| `Asset Catalog (.xcassets)` | ✅ works | untested | untested | untested |
| `NativeRepresentable Escape Hatch` | ✅ works | 🟡 shown | 🟡 shown | untested |

## Changing this

Add a check, name it in `Tools/compatibility/evidence.txt`, then run `python3 Tools/compatibility/scorecard.py render`. The comment at the top of `evidence.txt` explains the format.
