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
| Shared logic | 111 | 6 | 48 |
| Linux | 85 | 48 | 32 |
| Windows | 91 | 32 | 42 |
| Android | 68 | 13 | 84 |

On Android most checks use the real Compose toolkit with a stand-in for the Swift side; those marked `device` in `evidence.txt` run a release app with the real Swift library on emulators.

## Known gaps

| | Where | What |
| --- | --- | --- |
| `DocumentGroup` | all | shows one document at a time; closing the window doesn't ask to save (strata-s4u) |
| `DocumentGroup` | Windows | can't open or save, for lack of file dialogs (strata-33m) |
| `DocumentGroup` | Android | can't open or save, for lack of file dialogs (strata-ujg) |
| `ScenePhase` | Windows | always .active (strata-czz) |
| `@AppStorage` | all | doesn't notice values written to UserDefaults directly (strata-977) |
| `@SceneStorage` | Linux | lost when the app quits (strata-0dt) |
| `@SceneStorage` | Windows | lost when the app quits (strata-0dt) |
| `ZStack` | all | a view put before the others replaces the native views behind it (state is kept) |
| `List` | Linux | End and Page Down can't reach rows that aren't built yet |
| `List` | all | rows far out of view lose their @State |
| `Form` | all | .formStyle(.grouped) changes nothing (strata-roi.9) |
| `.navigationTitle` | Android | .large isn't a large title (strata-roi.9) |
| `Tab / TabSection` | all | people can't reorder or hide tabs themselves |
| `Menu` | all | .menuStyle changes nothing (strata-roi.9) |
| `.fileImporter / .fileExporter` | Windows | always fails, for lack of file dialogs (strata-33m) |
| `.fileImporter / .fileExporter` | Android | always fails, for lack of file dialogs (strata-ujg) |
| `Text` | Windows | .minimumScaleFactor changes nothing (strata-roi.9) |
| `PasteButton` | Android | reads only what this app copied (strata-akh.22) |
| `Image` | Linux | images over 256 points shrink when they don't fit |

Modifiers that TepUI accepts but ignores say so once in the console of a debug build.

## Do existing apps compile?

Unchanged source of 14 sample and open-source apps, compiled on Linux on 2026-12-22 (commit 37af18c): **5 of 14 compile completely**, and 385 of 448 files have no errors. Compiling says nothing about how an app looks or behaves.

Files that import something TepUI has no replacement for are left out, and count as not compiling.

| App | Files without errors | Left out, for importing |
| --- | ---: | --- |
| ComposingCustomLayouts (Apple) | 12 of 12 |  |
| FocusCookbook (Apple) | 20 of 20 |  |
| NavigationCookbook (Apple) | 20 of 21 |  |
| BuildingAGreatMacApp / GardenApp (Apple) | 20 of 22 | `AppKit` |
| ManagingModelData (Apple) | 8 of 8 |  |
| FoodTruckKit (Apple) | 24 of 30 | `CoreLocation`, `AuthenticationServices` |
| DestinationVideo (Apple) | 34 of 45 | `RealityKit`, `GroupActivities`, `AVFoundation`, `Studio`, `UIKit`, `AppKit`, `CoreMedia` |
| Landmarks Liquid Glass (Apple) | 29 of 37 | `MapKit`, `CoreLocation` |
| TodoListMVVM (SwiftfulThinking) | 7 of 7 |  |
| HackerNews (matteom) | 5 of 5 |  |
| NavMultiplatform (tunds) | 27 of 32 | `UserNotifications`, `FirebaseMessaging`, `FirebaseCore`, `MapKit`, `CoreLocation`, `UIKit` |
| GithubUsers (meetAhmed) | 17 of 19 | `UIKit` |
| Basic-Car-Maintenance (mikaelacaron) | 25 of 47 | `FirebaseFirestore`, `UIKit`, `TipKit`, `FirebaseAuth`, `PDFKit`, `AuthenticationServices`, `FirebaseAnalytics`, `FirebaseCore` … |
| NativeAppTemplate-Free-iOS | 137 of 143 | `TipKit`, `UIKit`, `Security`, `Network` |

## Everything

### App & Scenes

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `App` | ✅ works | ✅ works | untested | ✅ works |
| `WindowGroup` | ✅ works | ✅ works | untested | ✅ works |
| `Settings` | untested | untested | untested | untested |
| `DocumentGroup` | ✅ works (gap) | 🟡 shown (gap) | 🟡 shown (gap) | untested (gap) |
| `Window` | ✅ works | 🟡 shown | 🟡 shown | untested |
| `MenuBarExtra` | 🟡 shown | untested | untested | untested |
| `Commands` | ✅ works | ✅ works | ✅ works | untested |
| `CommandMenu` | ✅ works | ✅ works | ✅ works | untested |
| `CommandGroup` | ✅ works | untested | ✅ works | untested |
| `SidebarCommands` | untested | untested | untested | untested |
| `ScenePhase` | ✅ works | 🟡 shown | untested (gap) | ✅ works |
| `#Preview` | untested | untested | untested | untested |

### State & Data Flow

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `@State` | ✅ works | ✅ works | ✅ works | ✅ works |
| `@Binding` | ✅ works | ✅ works | ✅ works | ✅ works |
| `@Environment` | ✅ works | ✅ works | ✅ works | ✅ works |
| `@Observable / @Bindable` | ✅ works | ✅ works | ✅ works | untested |
| `@StateObject` | ✅ works | ✅ works | ✅ works | untested |
| `@ObservedObject` | ✅ works | ✅ works | ✅ works | untested |
| `@EnvironmentObject` | ✅ works | ✅ works | ✅ works | untested |
| `@AppStorage` | ✅ works (gap) | untested (gap) | 🟡 shown (gap) | ✅ works (gap) |
| `@SceneStorage` | ✅ works | ✅ works (gap) | ✅ works (gap) | ✅ works |
| `@FocusState` | ✅ works | ✅ works | untested | ✅ works |
| `@FocusedValue` | ✅ works | 🟡 shown | 🟡 shown | untested |
| `@FocusedBinding` | ✅ works | 🟡 shown | 🟡 shown | untested |
| `@Namespace` | untested | 🟡 shown | 🟡 shown | untested |
| `PreferenceKey` | ✅ works | 🟡 shown | 🟡 shown | untested |
| `.task` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.onAppear` | ✅ works | ✅ works | ✅ works | untested |
| `.onDisappear` | ✅ works | ✅ works | ✅ works | untested |
| `.onChange` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.onReceive` | ✅ works | ✅ works | ✅ works | untested |

### Layout & Geometry

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `VStack` | ✅ works | ✅ works | ✅ works | ✅ works |
| `HStack` | ✅ works | ✅ works | ✅ works | ✅ works |
| `ZStack` | ✅ works (gap) | ✅ works (gap) | ✅ works (gap) | ✅ works (gap) |
| `Spacer` | ✅ works | ✅ works | ✅ works | ✅ works |
| `Divider` | untested | 🟡 shown | ✅ works | untested |
| `Grid` | untested | ✅ works | ✅ works | ✅ works |
| `GridRow` | untested | ✅ works | ✅ works | ✅ works |
| `LazyVGrid` | untested | ✅ works | ✅ works | ✅ works |
| `LazyHGrid` | untested | untested | untested | untested |
| `LazyVStack` | ✅ works | untested | ✅ works | ✅ works |
| `LazyHStack` | untested | 🟡 shown | 🟡 shown | untested |
| `GeometryReader` | ✅ works | ✅ works | 🟡 shown | ✅ works |
| `Layout` | ✅ works | ✅ works | ✅ works | ✅ works |
| `AnyLayout` | ✅ works | 🟡 shown | 🟡 shown | untested |
| `ViewThatFits` | ✅ works | ✅ works | 🟡 shown | untested |
| `CGAffineTransform` | untested | 🟡 shown | 🟡 shown | untested |
| `.frame` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.padding` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.overlay` | ✅ works | untested | untested | ✅ works |
| `.background` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.aspectRatio` | ✅ works | untested | ✅ works | untested |
| `.fixedSize` | untested | untested | untested | untested |
| `.layoutPriority` | 🟡 shown | 🟡 shown | 🟡 shown | 🟡 shown |
| `.ignoresSafeArea` | 🟡 shown | untested | untested | untested |
| `.containerRelativeFrame` | ✅ works | 🟡 shown | 🟡 shown | untested |

### Structural Containers

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `List` | ✅ works (gap) | ✅ works (gap) | ✅ works (gap) | ✅ works (gap) |
| `ForEach` | ✅ works | ✅ works | untested | ✅ works |
| `ScrollView` | untested | ✅ works | ✅ works | ✅ works |
| `ScrollViewReader` | ✅ works | ✅ works | ✅ works | ✅ works |
| `Form` | untested (gap) | 🟡 shown (gap) | ✅ works (gap) | untested (gap) |
| `Section` | ✅ works | 🟡 shown | ✅ works | ✅ works |
| `Group` | ✅ works | untested | untested | untested |
| `GroupBox` | untested | 🟡 shown | ✅ works | 🟡 shown |
| `DisclosureGroup` | ✅ works | ✅ works | ✅ works | ✅ works |
| `OutlineGroup` | ✅ works | untested | untested | untested |
| `Table` | ✅ works | ✅ works | ✅ works | ✅ works |
| `ContentUnavailableView` | untested | ✅ works | ✅ works | untested |
| `HSplitView / VSplitView` | untested | 🟡 shown | 🟡 shown | 🟡 shown |
| `EditButton / .onDelete / .onMove` | untested | ✅ works | untested | untested |

### Navigation & Chrome

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `NavigationStack` | ✅ works | ✅ works | ✅ works | ✅ works |
| `NavigationSplitView` | ✅ works | ✅ works | ✅ works | ✅ works |
| `NavigationView` | untested | untested | untested | untested |
| `NavigationLink` | ✅ works | ✅ works | ✅ works | ✅ works |
| `NavigationPath` | ✅ works | untested | untested | untested |
| `.navigationDestination` | ✅ works | untested | ✅ works | untested |
| `.navigationTitle` | untested | ✅ works | ✅ works | ✅ works (gap) |
| `TabView` | ✅ works | ✅ works | ✅ works | ✅ works |
| `Tab / TabSection` | ✅ works (gap) | untested (gap) | untested (gap) | untested (gap) |
| `.toolbar` | untested | ✅ works | ✅ works | ✅ works |
| `ToolbarItem` | untested | ✅ works | ✅ works | ✅ works |
| `.searchable` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.inspector` | ✅ works | ✅ works | ✅ works | untested |
| `.refreshable` | ✅ works | untested | untested | untested |
| `.swipeActions` | ✅ works | untested | untested | 🟡 shown |
| `.badge` | untested | ✅ works | ✅ works | untested |

### Presentations & Menus

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `.sheet` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.fullScreenCover` | untested | ✅ works | ✅ works | untested |
| `.popover` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.alert` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.confirmationDialog` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.contextMenu` | ✅ works | ✅ works | untested | untested |
| `Menu` | untested (gap) | 🟡 shown (gap) | 🟡 shown (gap) | ✅ works (gap) |
| `.fileImporter / .fileExporter` | ✅ works | ✅ works | untested (gap) | untested (gap) |
| `ShareLink` | 🟡 shown | untested | untested | untested |
| `@Environment(\.dismiss)` | ✅ works | ✅ works | ✅ works | untested |

### Controls & Inputs

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `Text` | untested | ✅ works | ✅ works (gap) | ✅ works |
| `Label` | ✅ works | untested | ✅ works | ✅ works |
| `Button` | untested | ✅ works | ✅ works | ✅ works |
| `Toggle` | untested | ✅ works | ✅ works | ✅ works |
| `TextField` | untested | ✅ works | ✅ works | ✅ works |
| `SecureField` | ✅ works | untested | untested | ✅ works |
| `TextEditor` | untested | ✅ works | ✅ works | untested |
| `Picker` | ✅ works | ✅ works | ✅ works | untested |
| `DatePicker` | ✅ works | 🟡 shown | untested | untested |
| `ColorPicker` | ✅ works | ✅ works | untested | ✅ works |
| `Slider` | ✅ works | 🟡 shown | 🟡 shown | untested |
| `Stepper` | ✅ works | 🟡 shown | untested | 🟡 shown |
| `ProgressView` | untested | ✅ works | ✅ works | untested |
| `Gauge` | ✅ works | ✅ works | untested | untested |
| `Link` | ✅ works | ✅ works | 🟡 shown | ✅ works |
| `MultiDatePicker` | ✅ works | 🟡 shown | 🟡 shown | untested |
| `PasteButton` | ✅ works | untested | untested | untested (gap) |
| `RenameButton` | ✅ works | ✅ works | ✅ works | ✅ works |

### Drawing, Media & Animation

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `Image` | ✅ works | ✅ works (gap) | ✅ works | ✅ works |
| `AsyncImage` | ✅ works | 🟡 shown | 🟡 shown | 🟡 shown |
| `Color` | untested | 🟡 shown | ✅ works | untested |
| `Shape (Rect/Circle/Capsule/RoundedRect)` | ✅ works | 🟡 shown | ✅ works | ✅ works |
| `LinearGradient` | untested | 🟡 shown | ✅ works | ✅ works |
| `RadialGradient` | untested | 🟡 shown | ✅ works | untested |
| `AngularGradient` | ✅ works | 🟡 shown | 🟡 shown | untested |
| `MeshGradient` | ✅ works | 🟡 shown | 🟡 shown | untested |
| `Canvas / GraphicsContext / Path` | ✅ works | 🟡 shown | ✅ works | untested |
| `TimelineView` | ✅ works | 🟡 shown | 🟡 shown | untested |
| `withAnimation / .animation` | ✅ works | ✅ works | ✅ works | untested |
| `.transition / AnyTransition` | 🟡 shown | 🟡 shown | 🟡 shown | untested |
| `PhaseAnimator / KeyframeAnimator` | ✅ works | 🟡 shown | 🟡 shown | 🟡 shown |
| `.matchedGeometryEffect` | untested | 🟡 shown | 🟡 shown | 🟡 shown |
| `.visualEffect / .scrollTransition` | untested | 🟡 shown | 🟡 shown | untested |
| `ImageRenderer` | ✅ works | untested | untested | untested |

### Styling & Modifiers

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `.font / Font` | ✅ works | 🟡 shown | ✅ works | ✅ works |
| `.foregroundStyle / .foregroundColor` | untested | 🟡 shown | ✅ works | untested |
| `.tint` | ✅ works | 🟡 shown | ✅ works | untested |
| `.opacity` | ✅ works | 🟡 shown | ✅ works | untested |
| `.clipShape / .cornerRadius` | ✅ works | untested | ✅ works | untested |
| `.border` | 🟡 shown | untested | untested | untested |
| `.shadow` | untested | 🟡 shown | ✅ works | untested |
| `.buttonStyle / ButtonStyle` | ✅ works | untested | ✅ works | untested |
| `.pickerStyle` | untested | ✅ works | ✅ works | untested |
| `.textFieldStyle` | untested | ✅ works | ✅ works | untested |
| `.listStyle` | untested | ✅ works | ✅ works | untested |
| `.toggleStyle / ToggleStyle` | ✅ works | ✅ works | 🟡 shown | ✅ works |
| `.progressViewStyle / ProgressViewStyle` | untested | ✅ works | ✅ works | untested |
| `.tabViewStyle` | ✅ works | ✅ works | ✅ works | untested |
| `ViewModifier` | ✅ works | untested | untested | untested |
| `Material (.ultraThinMaterial, etc.)` | untested | 🟡 shown | ✅ works | 🟡 shown |
| `.scaleEffect / .rotationEffect / .offset` | ✅ works | 🟡 shown | 🟡 shown | 🟡 shown |
| `.blur / .blendMode / .mask` | untested | 🟡 shown | 🟡 shown | 🟡 shown |
| `.glassEffect (Liquid Glass)` | untested | 🟡 shown | 🟡 shown | 🟡 shown |

### Accessibility, Input & Services

| | Shared logic | Linux | Windows | Android |
| --- | --- | --- | --- | --- |
| `.accessibilityLabel / Hint / Value / Hidden` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.onTapGesture` | ✅ works | ✅ works | ✅ works | ✅ works |
| `.onLongPressGesture` | ✅ works | ✅ works | untested | untested |
| `DragGesture / MagnificationGesture` | ✅ works | ✅ works | untested | ✅ works |
| `.onHover` | ✅ works | ✅ works | untested | ✅ works |
| `.onKeyPress / KeyPress` | ✅ works | ✅ works | untested | untested |
| `.keyboardShortcut` | untested | ✅ works | ✅ works | ✅ works |
| `.draggable / .dropDestination` | ✅ works | 🟡 shown | ✅ works | 🟡 shown |
| `.help (Tooltip)` | untested | 🟡 shown | untested | untested |
| `.disabled` | ✅ works | 🟡 shown | ✅ works | ✅ works |
| `.onSubmit` | ✅ works | untested | untested | ✅ works |
| `@Environment(\.openURL)` | ✅ works | ✅ works | untested | ✅ works |
| `@Environment(\.colorScheme)` | ✅ works | ✅ works | ✅ works | ✅ works |
| `@Environment(\.layoutDirection)` | untested | untested | untested | untested |
| `Asset Catalog (.xcassets)` | ✅ works | untested | untested | untested |
| `NativeRepresentable Escape Hatch` | ✅ works | 🟡 shown | 🟡 shown | untested |

## Changing this

Add a check, name it in `Tools/compatibility/evidence.txt`, then run `python3 Tools/compatibility/scorecard.py render`. The comment at the top of `evidence.txt` explains the format.
