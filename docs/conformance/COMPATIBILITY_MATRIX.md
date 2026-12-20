# TepUI Cross-Platform Compatibility Matrix (Theoretical × Empirical)

> Generated automatically by `Tools/compatibility/audit-compatibility.py` on **2026-12-20 18:46 UTC**.
>
> **How to read this report:** TepUI tracks compatibility on **two complementary axes**:
> 1. **Theoretical Surface Coverage** — all 165 canonical SwiftUI types, property wrappers, modifiers, scenes, and services in `Tools/compatibility/swiftui-surface.json`, objectively graded **L0–L4** per backend by introspecting `TepCore`, `TepGTK`, `TepAndroid`, `TepWinUI`, and `docs/conformance/*.md`.
> 2. **Empirical Real-World Corpus Coverage** — what real SwiftUI apps actually call across 15 official Apple `samplecode.md` & community repositories, yielding **usage-weighted readiness scores**, **ecosystem boundary maps**, and a **ranked Top-N gap queue**.

## Fidelity Levels (L0–L4)

| Level | Meaning |
| :---: | :--- |
| **L0** | Missing — compile error on non-Apple targets |
| **L1** | Compiles — source-compatible shim / graceful degradation |
| **L2** | Reconciled in `TepCore` descriptor/wire protocol, pending native rendering on target backend |
| **L3** | Native widget rendered & interactive on target backend (or pure-core runtime feature) |
| **L4** | Live visual, layout, and interaction verified in platform conformance harness |

## 1. Executive Scorecard — Theoretical vs. Usage-Weighted Readiness

| Platform | Theoretical ≥L1 (Compiles) | Theoretical ≥L3 (Native) | Theoretical L4 (Harness) | Empirical ≥L1 (Weighted) | Empirical ≥L3 (Weighted) | Empirical L4 (Weighted) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Apple SwiftUI** (macOS/iOS) | 100.0% | 100.0% | 100.0% | **100.0%** | **100.0%** | **100.0%** |
| **Linux** (GTK4 + libadwaita) | 90.3% | 77.0% | 46.1% | **99.6%** | **97.2%** | **84.7%** |
| **Windows** (WinUI 3) | 90.3% | 75.8% | 46.1% | **99.6%** | **97.1%** | **84.7%** |
| **Android** (Jetpack Compose M3) | 90.3% | 75.2% | 46.1% | **99.6%** | **97.0%** | **84.7%** |

*Empirical weights derived from **4,426 SwiftUI call sites** across **15 apps** (**449 Swift files**, **365 portable** without Apple-proprietary framework imports).*

## 2. Theoretical Surface Coverage by Domain (165 Canonical Symbols)

| Domain | Symbols | GTK4 ≥L1 / ≥L3 / L4 | WinUI 3 ≥L1 / ≥L3 / L4 | Compose M3 ≥L1 / ≥L3 / L4 | L0 Missing |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **App & Scenes** | 12 | 10 / 7 / 5 | 10 / 7 / 5 | 10 / 7 / 5 | 2 |
| **State & Data Flow** | 19 | 19 / 15 / 3 | 19 / 15 / 3 | 19 / 15 / 3 | 0 |
| **Layout & Geometry** | 25 | 23 / 17 / 13 | 23 / 17 / 13 | 23 / 17 / 13 | 2 |
| **Structural Containers** | 14 | 13 / 13 / 8 | 13 / 13 / 8 | 13 / 13 / 8 | 1 |
| **Navigation & Chrome** | 16 | 15 / 14 / 11 | 15 / 14 / 11 | 15 / 14 / 11 | 1 |
| **Presentations & Menus** | 10 | 9 / 9 / 7 | 9 / 9 / 7 | 9 / 9 / 7 | 1 |
| **Controls & Inputs** | 18 | 16 / 15 / 7 | 16 / 15 / 7 | 16 / 15 / 7 | 2 |
| **Drawing, Media & Animation** | 16 | 11 / 9 / 7 | 11 / 9 / 7 | 11 / 9 / 7 | 5 |
| **Styling & Modifiers** | 19 | 17 / 13 / 11 | 17 / 13 / 11 | 17 / 13 / 11 | 2 |
| **Accessibility, Input & Services** | 16 | 16 / 15 / 4 | 16 / 13 / 4 | 16 / 12 / 4 | 0 |

## 3. Empirical Real-World Corpus Audit (15 Apps)

| App | Tier | Swift Files | Portable Files | Linux `swiftc` Typecheck | Apple-Proprietary Frameworks Skipped |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **ComposingCustomLayouts (Apple)** | A-Apple | 12 | 12 | **PASS (0 errors)** | none |
| **FocusCookbook (Apple)** | A-Apple | 20 | 20 | **PASS (0 errors)** | none |
| **NavigationCookbook (Apple)** | A-Apple | 21 | 21 | 1 errors | none |
| **BuildingAGreatMacApp / GardenApp (Apple)** | A-Apple | 22 | 19 | 3 errors | `AppKit`, `UniformTypeIdentifiers` |
| **ManagingModelData (Apple)** | A-Apple | 8 | 8 | **PASS (0 errors)** | none |
| **FoodTruckKit (Apple)** | A-Apple | 30 | 21 | 5 errors | `AuthenticationServices`, `CoreLocation`, `StoreKit`, `UniformTypeIdentifiers`, `os` |
| **DestinationVideo (Apple)** | A-Apple | 45 | 17 | 4 errors | `AVFoundation`, `AVKit`, `AppKit`, `CoreTransferable`, `RealityKit` (+4) |
| **Landmarks Liquid Glass (Apple)** | A-Apple | 37 | 31 | 4 errors | `CoreLocation`, `CoreTransferable`, `MapKit` |
| **TodoListMVVM (SwiftfulThinking)** | B-Community | 7 | 7 | 3 errors | none |
| **HackerNews (matteom)** | B-Community | 5 | 5 | 3 errors | none |
| **NavMultiplatform (tunds)** | B-Community | 32 | 28 | 5 errors | `CoreLocation`, `FirebaseCore`, `FirebaseMessaging`, `MapKit`, `UIKit` (+1) |
| **GithubUsers (meetAhmed)** | B-Community | 19 | 18 | 4 errors | `UIKit` |
| **Basic-Car-Maintenance (mikaelacaron)** | B-Community | 47 | 24 | 9 errors | `AuthenticationServices`, `Charts`, `CryptoKit`, `Firebase`, `FirebaseAnalytics` (+9) |
| **NativeAppTemplate-Free-iOS** | B-Community | 143 | 133 | 1 errors | `Network`, `Security`, `StoreKit`, `TipKit`, `UIKit` (+1) |
| **DropInSwiftUISample (TepUI)** | C-InRepo | 1 | 1 | **PASS (0 errors)** | none |

## 4. Empirical Symbol Usage Frequency (Top 25 Real-World Call Sites)

| Rank | SwiftUI Symbol | Apps Using | Total Call Sites | Apple | GTK4 | WinUI 3 | Compose M3 |
| :---: | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| 1 | `Text` | 15 | 512 | L4 | L4 | L4 | L4 |
| 2 | `.padding` | 14 | 215 | L4 | L4 | L4 | L4 |
| 3 | `Color` | 13 | 195 | L4 | L4 | L4 | L4 |
| 4 | `@State` | 14 | 182 | L4 | L4 | L4 | L4 |
| 5 | `.font / Font` | 15 | 178 | L4 | L4 | L4 | L4 |
| 6 | `.frame` | 13 | 164 | L4 | L4 | L4 | L4 |
| 7 | `Button` | 13 | 146 | L4 | L4 | L4 | L4 |
| 8 | `@Environment` | 10 | 146 | L4 | L4 | L4 | L4 |
| 9 | `.foregroundStyle / .foregroundColor` | 13 | 144 | L4 | L4 | L4 | L4 |
| 10 | `VStack` | 15 | 142 | L4 | L4 | L4 | L4 |
| 11 | `Image` | 12 | 130 | L4 | L4 | L4 | L4 |
| 12 | `Section` | 8 | 105 | L4 | L4 | L4 | L4 |
| 13 | `#Preview` | 10 | 98 | L4 | L3 | L3 | L3 |
| 14 | `NavigationStack` | 11 | 88 | L4 | L4 | L4 | L4 |
| 15 | `ForEach` | 12 | 81 | L4 | L4 | L4 | L4 |
| 16 | `HStack` | 13 | 76 | L4 | L4 | L4 | L4 |
| 17 | `.navigationTitle` | 13 | 73 | L4 | L4 | L4 | L4 |
| 18 | `Spacer` | 12 | 70 | L4 | L4 | L4 | L4 |
| 19 | `.background` | 12 | 68 | L4 | L4 | L4 | L4 |
| 20 | `@Observable / @Bindable` | 8 | 64 | L4 | L3 | L3 | L3 |
| 21 | `.toolbar` | 10 | 59 | L4 | L4 | L4 | L4 |
| 22 | `Label` | 11 | 55 | L4 | L4 | L4 | L4 |
| 23 | `Shape (Rect/Circle/Capsule/RoundedRect)` | 12 | 51 | L4 | L4 | L4 | L4 |
| 24 | `ToolbarItem` | 8 | 51 | L4 | L4 | L4 | L4 |
| 25 | `NavigationLink` | 11 | 50 | L4 | L4 | L4 | L4 |

## 5. Prioritized Gap Queue (Ranked by Empirical Impact = Apps × Calls)

### 5.1 High-Impact L1/L2 Shims to Promote to L3 Native Behavior

| Symbol | Apps | Calls | GTK4 | WinUI 3 | Compose M3 |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `.aspectRatio` | 9 | 29 | L1 | L1 | L1 |
| `.scaleEffect / .rotationEffect / .offset` | 7 | 14 | L1 | L1 | L1 |
| `.ignoresSafeArea` | 3 | 10 | L1 | L1 | L1 |
| `.fixedSize` | 4 | 7 | L1 | L1 | L1 |
| `@Namespace` | 2 | 9 | L1 | L1 | L1 |
| `ViewThatFits` | 3 | 5 | L1 | L1 | L1 |
| `SidebarCommands` | 3 | 3 | L1 | L1 | L1 |
| `Layout` | 2 | 4 | L1 | L1 | L1 |
| `PreferenceKey` | 2 | 4 | L1 | L1 | L1 |
| `AnyLayout` | 1 | 5 | L1 | L1 | L1 |
| `.onKeyPress / KeyPress` | 1 | 5 | L3 | L2 | L2 |
| `.progressViewStyle / ProgressViewStyle` | 1 | 4 | L1 | L1 | L1 |
| `.refreshable` | 1 | 4 | L2 | L2 | L2 |
| `.help (Tooltip)` | 2 | 2 | L3 | L3 | L1 |
| `.toggleStyle / ToggleStyle` | 1 | 2 | L1 | L1 | L1 |

### 5.2 L0 Missing SwiftUI Symbols Observed in Corpus

| Symbol | Apps | Calls |
| :--- | :---: | :---: |
| `Tab / TabSection` | 1 | 9 |
| `.containerRelativeFrame` | 1 | 3 |
| `ImageRenderer` | 1 | 1 |
| `.tabViewStyle` | 1 | 1 |
| `.blur / .blendMode / .mask` | 1 | 1 |
| `.fullScreenCover` | 1 | 1 |

### 5.3 Top Live `swiftc` Error Clusters on Portable Subsets

| Category | Error Message | Count | Apps Affected |
| :--- | :--- | :---: | :--- |
| `missing_swiftui_api` | `type 'Bundle?' has no member 'module'` | 5 | FoodTruckKit (Apple) |
| `other` | `failed to produce diagnostic for expression; please submit a bug report (https://swift.org/contri...` | 3 | DestinationVideo (Apple), Landmarks Liquid Glass (Apple) |
| `missing_swiftui_api` | `cannot find 'ModelData' in scope` | 2 | Landmarks Liquid Glass (Apple) |
| `foundation_linux_diff` | `type 'URLSession' (aka 'AnyObject') has no member 'shared'` | 2 | HackerNews (matteom) |
| `other` | `generic parameter 'C' could not be inferred` | 2 | Basic-Car-Maintenance (mikaelacaron), NavMultiplatform (tunds) |
| `missing_swiftui_api` | `initializer 'init(_:)' requires that 'Binding<Subject>' conform to 'StringProtocol'` | 2 | Basic-Car-Maintenance (mikaelacaron), NavMultiplatform (tunds) |
| `foundation_linux_diff` | `'URLSession' is unavailable: This type has moved to the FoundationNetworking module. Import that ...` | 2 | GithubUsers (meetAhmed) |
| `missing_swiftui_api` | `cannot find 'Vehicle' in scope` | 2 | Basic-Car-Maintenance (mikaelacaron) |
| `foundation_linux_diff` | `type 'URL' has no member 'cachesDirectory'` | 1 | NavigationCookbook (Apple) |
| `missing_swiftui_api` | `generic struct 'StateObject' requires that 'Store' conform to 'ObservableObject'` | 1 | BuildingAGreatMacApp / GardenApp (Apple) |
| `missing_swiftui_api` | `cannot find 'ImportFromDevicesCommands' in scope` | 1 | BuildingAGreatMacApp / GardenApp (Apple) |
| `missing_swiftui_api` | `generic struct 'EnvironmentObject' requires that 'Store' conform to 'ObservableObject'` | 1 | BuildingAGreatMacApp / GardenApp (Apple) |
| `missing_swiftui_api` | `cannot find 'PlayerModel' in scope` | 1 | DestinationVideo (Apple) |
| `missing_swiftui_api` | `type 'PreviewTrait<Preview.ViewTraits>' has no member 'previewData'` | 1 | DestinationVideo (Apple) |
| `missing_swiftui_api` | `cannot find 'DestinationTabs' in scope` | 1 | DestinationVideo (Apple) |

## 6. Ecosystem Boundary Census (Non-SwiftUI Imports Across Corpus)

These imports define the boundary between **SwiftUI drop-in compatibility** (TepUI's responsibility) and **Apple-proprietary SDK frameworks** (which apps isolate behind cross-platform protocols or conditional `#if os(...)` services):

| Apple-Proprietary Framework | Files Importing Across Corpus |
| :--- | :---: |
| `SwiftData` | 23 |
| `FirebaseFirestore` | 10 |
| `UIKit` | 8 |
| `UniformTypeIdentifiers` | 6 |
| `os` | 6 |
| `CoreLocation` | 6 |
| `StoreKit` | 6 |
| `MapKit` | 6 |
| `TipKit` | 5 |
| `AuthenticationServices` | 3 |
| `RealityKit` | 3 |
| `AVKit` | 3 |
| `AppKit` | 2 |
| `AVFoundation` | 2 |
| `CoreTransferable` | 2 |

## 7. Full Theoretical Surface Breakdown (L0–L4 per Backend)

<details>
<summary>Expand all 165 canonical SwiftUI symbols across Apple, GTK4, WinUI 3, and Compose M3</summary>

| Domain | Symbol | Kind | Apple | GTK4 | WinUI 3 | Compose M3 |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| App & Scenes | `App` | protocol | L4 | L4 | L4 | L4 |
| App & Scenes | `WindowGroup` | scene | L4 | L4 | L4 | L4 |
| App & Scenes | `Settings` | scene | L4 | L1 | L1 | L1 |
| App & Scenes | `DocumentGroup` | scene | L4 | L0 | L0 | L0 |
| App & Scenes | `Window` | scene | L4 | L1 | L1 | L1 |
| App & Scenes | `MenuBarExtra` | scene | L4 | L0 | L0 | L0 |
| App & Scenes | `Commands` | protocol | L4 | L4 | L4 | L4 |
| App & Scenes | `CommandMenu` | scene | L4 | L4 | L4 | L4 |
| App & Scenes | `CommandGroup` | scene | L4 | L4 | L4 | L4 |
| App & Scenes | `SidebarCommands` | scene | L4 | L1 | L1 | L1 |
| App & Scenes | `ScenePhase` | enum | L4 | L3 | L3 | L3 |
| App & Scenes | `#Preview` | macro | L4 | L3 | L3 | L3 |
| State & Data Flow | `@State` | propertyWrapper | L4 | L4 | L4 | L4 |
| State & Data Flow | `@Binding` | propertyWrapper | L4 | L4 | L4 | L4 |
| State & Data Flow | `@Environment` | propertyWrapper | L4 | L4 | L4 | L4 |
| State & Data Flow | `@Observable / @Bindable` | propertyWrapper | L4 | L3 | L3 | L3 |
| State & Data Flow | `@StateObject` | propertyWrapper | L4 | L3 | L3 | L3 |
| State & Data Flow | `@ObservedObject` | propertyWrapper | L4 | L3 | L3 | L3 |
| State & Data Flow | `@EnvironmentObject` | propertyWrapper | L4 | L3 | L3 | L3 |
| State & Data Flow | `@AppStorage` | propertyWrapper | L4 | L3 | L3 | L3 |
| State & Data Flow | `@SceneStorage` | propertyWrapper | L4 | L3 | L3 | L3 |
| State & Data Flow | `@FocusState` | propertyWrapper | L4 | L3 | L3 | L3 |
| State & Data Flow | `@FocusedValue` | propertyWrapper | L4 | L1 | L1 | L1 |
| State & Data Flow | `@FocusedBinding` | propertyWrapper | L4 | L1 | L1 | L1 |
| State & Data Flow | `@Namespace` | propertyWrapper | L4 | L1 | L1 | L1 |
| State & Data Flow | `PreferenceKey` | protocol | L4 | L1 | L1 | L1 |
| State & Data Flow | `.task` | modifier | L4 | L3 | L3 | L3 |
| State & Data Flow | `.onAppear` | modifier | L4 | L3 | L3 | L3 |
| State & Data Flow | `.onDisappear` | modifier | L4 | L3 | L3 | L3 |
| State & Data Flow | `.onChange` | modifier | L4 | L3 | L3 | L3 |
| State & Data Flow | `.onReceive` | modifier | L4 | L3 | L3 | L3 |
| Layout & Geometry | `VStack` | view | L4 | L4 | L4 | L4 |
| Layout & Geometry | `HStack` | view | L4 | L4 | L4 | L4 |
| Layout & Geometry | `ZStack` | view | L4 | L4 | L4 | L4 |
| Layout & Geometry | `Spacer` | view | L4 | L4 | L4 | L4 |
| Layout & Geometry | `Divider` | view | L4 | L4 | L4 | L4 |
| Layout & Geometry | `Grid` | view | L4 | L4 | L4 | L4 |
| Layout & Geometry | `GridRow` | view | L4 | L4 | L4 | L4 |
| Layout & Geometry | `LazyVGrid` | view | L4 | L4 | L4 | L4 |
| Layout & Geometry | `LazyHGrid` | view | L4 | L4 | L4 | L4 |
| Layout & Geometry | `LazyVStack` | view | L4 | L3 | L3 | L3 |
| Layout & Geometry | `LazyHStack` | view | L4 | L3 | L3 | L3 |
| Layout & Geometry | `GeometryReader` | view | L4 | L3 | L3 | L3 |
| Layout & Geometry | `Layout` | protocol | L4 | L1 | L1 | L1 |
| Layout & Geometry | `AnyLayout` | struct | L4 | L1 | L1 | L1 |
| Layout & Geometry | `ViewThatFits` | view | L4 | L1 | L1 | L1 |
| Layout & Geometry | `CGAffineTransform` | struct | L4 | L3 | L3 | L3 |
| Layout & Geometry | `.frame` | modifier | L4 | L4 | L4 | L4 |
| Layout & Geometry | `.padding` | modifier | L4 | L4 | L4 | L4 |
| Layout & Geometry | `.overlay` | modifier | L4 | L4 | L4 | L4 |
| Layout & Geometry | `.background` | modifier | L4 | L4 | L4 | L4 |
| Layout & Geometry | `.aspectRatio` | modifier | L4 | L1 | L1 | L1 |
| Layout & Geometry | `.fixedSize` | modifier | L4 | L1 | L1 | L1 |
| Layout & Geometry | `.layoutPriority` | modifier | L4 | L0 | L0 | L0 |
| Layout & Geometry | `.ignoresSafeArea` | modifier | L4 | L1 | L1 | L1 |
| Layout & Geometry | `.containerRelativeFrame` | modifier | L4 | L0 | L0 | L0 |
| Structural Containers | `List` | view | L4 | L4 | L4 | L4 |
| Structural Containers | `ForEach` | view | L4 | L4 | L4 | L4 |
| Structural Containers | `ScrollView` | view | L4 | L4 | L4 | L4 |
| Structural Containers | `ScrollViewReader` | view | L4 | L3 | L3 | L3 |
| Structural Containers | `Form` | view | L4 | L4 | L4 | L4 |
| Structural Containers | `Section` | view | L4 | L4 | L4 | L4 |
| Structural Containers | `Group` | view | L4 | L4 | L4 | L4 |
| Structural Containers | `GroupBox` | view | L4 | L3 | L3 | L3 |
| Structural Containers | `DisclosureGroup` | view | L4 | L3 | L3 | L3 |
| Structural Containers | `OutlineGroup` | view | L4 | L0 | L0 | L0 |
| Structural Containers | `Table` | view | L4 | L4 | L4 | L4 |
| Structural Containers | `ContentUnavailableView` | view | L4 | L4 | L4 | L4 |
| Structural Containers | `HSplitView / VSplitView` | view | L4 | L3 | L3 | L3 |
| Structural Containers | `EditButton / .onDelete / .onMove` | view | L4 | L3 | L3 | L3 |
| Navigation & Chrome | `NavigationStack` | view | L4 | L4 | L4 | L4 |
| Navigation & Chrome | `NavigationSplitView` | view | L4 | L4 | L4 | L4 |
| Navigation & Chrome | `NavigationView` | view | L4 | L3 | L3 | L3 |
| Navigation & Chrome | `NavigationLink` | view | L4 | L4 | L4 | L4 |
| Navigation & Chrome | `NavigationPath` | struct | L4 | L4 | L4 | L4 |
| Navigation & Chrome | `.navigationDestination` | modifier | L4 | L4 | L4 | L4 |
| Navigation & Chrome | `.navigationTitle` | modifier | L4 | L4 | L4 | L4 |
| Navigation & Chrome | `TabView` | view | L4 | L4 | L4 | L4 |
| Navigation & Chrome | `Tab / TabSection` | view | L4 | L0 | L0 | L0 |
| Navigation & Chrome | `.toolbar` | modifier | L4 | L4 | L4 | L4 |
| Navigation & Chrome | `ToolbarItem` | struct | L4 | L4 | L4 | L4 |
| Navigation & Chrome | `.searchable` | modifier | L4 | L4 | L4 | L4 |
| Navigation & Chrome | `.inspector` | modifier | L4 | L3 | L3 | L3 |
| Navigation & Chrome | `.refreshable` | modifier | L4 | L2 | L2 | L2 |
| Navigation & Chrome | `.swipeActions` | modifier | L4 | L3 | L3 | L3 |
| Navigation & Chrome | `.badge` | modifier | L4 | L4 | L4 | L4 |
| Presentations & Menus | `.sheet` | modifier | L4 | L4 | L4 | L4 |
| Presentations & Menus | `.fullScreenCover` | modifier | L4 | L0 | L0 | L0 |
| Presentations & Menus | `.popover` | modifier | L4 | L4 | L4 | L4 |
| Presentations & Menus | `.alert` | modifier | L4 | L4 | L4 | L4 |
| Presentations & Menus | `.confirmationDialog` | modifier | L4 | L4 | L4 | L4 |
| Presentations & Menus | `.contextMenu` | modifier | L4 | L4 | L4 | L4 |
| Presentations & Menus | `Menu` | view | L4 | L4 | L4 | L4 |
| Presentations & Menus | `.fileImporter / .fileExporter` | modifier | L4 | L3 | L3 | L3 |
| Presentations & Menus | `ShareLink` | view | L4 | L3 | L3 | L3 |
| Presentations & Menus | `@Environment(\.dismiss)` | environment | L4 | L4 | L4 | L4 |
| Controls & Inputs | `Text` | view | L4 | L4 | L4 | L4 |
| Controls & Inputs | `Label` | view | L4 | L4 | L4 | L4 |
| Controls & Inputs | `Button` | view | L4 | L4 | L4 | L4 |
| Controls & Inputs | `Toggle` | view | L4 | L4 | L4 | L4 |
| Controls & Inputs | `TextField` | view | L4 | L4 | L4 | L4 |
| Controls & Inputs | `SecureField` | view | L4 | L4 | L4 | L4 |
| Controls & Inputs | `TextEditor` | view | L4 | L3 | L3 | L3 |
| Controls & Inputs | `Picker` | view | L4 | L4 | L4 | L4 |
| Controls & Inputs | `DatePicker` | view | L4 | L3 | L3 | L3 |
| Controls & Inputs | `ColorPicker` | view | L4 | L3 | L3 | L3 |
| Controls & Inputs | `Slider` | view | L4 | L3 | L3 | L3 |
| Controls & Inputs | `Stepper` | view | L4 | L3 | L3 | L3 |
| Controls & Inputs | `ProgressView` | view | L4 | L3 | L3 | L3 |
| Controls & Inputs | `Gauge` | view | L4 | L3 | L3 | L3 |
| Controls & Inputs | `Link` | view | L4 | L3 | L3 | L3 |
| Controls & Inputs | `MultiDatePicker` | view | L4 | L0 | L0 | L0 |
| Controls & Inputs | `PasteButton` | view | L4 | L1 | L1 | L1 |
| Controls & Inputs | `RenameButton` | view | L4 | L0 | L0 | L0 |
| Drawing, Media & Animation | `Image` | view | L4 | L4 | L4 | L4 |
| Drawing, Media & Animation | `AsyncImage` | view | L4 | L3 | L3 | L3 |
| Drawing, Media & Animation | `Color` | view | L4 | L4 | L4 | L4 |
| Drawing, Media & Animation | `Shape (Rect/Circle/Capsule/RoundedRect)` | protocol | L4 | L4 | L4 | L4 |
| Drawing, Media & Animation | `LinearGradient` | view | L4 | L4 | L4 | L4 |
| Drawing, Media & Animation | `RadialGradient` | view | L4 | L4 | L4 | L4 |
| Drawing, Media & Animation | `AngularGradient` | view | L4 | L0 | L0 | L0 |
| Drawing, Media & Animation | `MeshGradient` | view | L4 | L0 | L0 | L0 |
| Drawing, Media & Animation | `Canvas / GraphicsContext / Path` | view | L4 | L3 | L3 | L3 |
| Drawing, Media & Animation | `TimelineView` | view | L4 | L1 | L1 | L1 |
| Drawing, Media & Animation | `withAnimation / .animation` | modifier | L4 | L4 | L4 | L4 |
| Drawing, Media & Animation | `.transition / AnyTransition` | modifier | L4 | L4 | L4 | L4 |
| Drawing, Media & Animation | `PhaseAnimator / KeyframeAnimator` | view | L4 | L0 | L0 | L0 |
| Drawing, Media & Animation | `.matchedGeometryEffect` | modifier | L4 | L1 | L1 | L1 |
| Drawing, Media & Animation | `.visualEffect / .scrollTransition` | modifier | L4 | L0 | L0 | L0 |
| Drawing, Media & Animation | `ImageRenderer` | class | L4 | L0 | L0 | L0 |
| Styling & Modifiers | `.font / Font` | modifier | L4 | L4 | L4 | L4 |
| Styling & Modifiers | `.foregroundStyle / .foregroundColor` | modifier | L4 | L4 | L4 | L4 |
| Styling & Modifiers | `.tint` | modifier | L4 | L4 | L4 | L4 |
| Styling & Modifiers | `.opacity` | modifier | L4 | L4 | L4 | L4 |
| Styling & Modifiers | `.clipShape / .cornerRadius` | modifier | L4 | L4 | L4 | L4 |
| Styling & Modifiers | `.border` | modifier | L4 | L4 | L4 | L4 |
| Styling & Modifiers | `.shadow` | modifier | L4 | L4 | L4 | L4 |
| Styling & Modifiers | `.buttonStyle / ButtonStyle` | modifier | L4 | L4 | L4 | L4 |
| Styling & Modifiers | `.pickerStyle` | modifier | L4 | L4 | L4 | L4 |
| Styling & Modifiers | `.textFieldStyle` | modifier | L4 | L4 | L4 | L4 |
| Styling & Modifiers | `.listStyle` | modifier | L4 | L4 | L4 | L4 |
| Styling & Modifiers | `.toggleStyle / ToggleStyle` | modifier | L4 | L1 | L1 | L1 |
| Styling & Modifiers | `.progressViewStyle / ProgressViewStyle` | modifier | L4 | L1 | L1 | L1 |
| Styling & Modifiers | `.tabViewStyle` | modifier | L4 | L0 | L0 | L0 |
| Styling & Modifiers | `ViewModifier` | protocol | L4 | L3 | L3 | L3 |
| Styling & Modifiers | `Material (.ultraThinMaterial, etc.)` | struct | L4 | L3 | L3 | L3 |
| Styling & Modifiers | `.scaleEffect / .rotationEffect / .offset` | modifier | L4 | L1 | L1 | L1 |
| Styling & Modifiers | `.blur / .blendMode / .mask` | modifier | L4 | L0 | L0 | L0 |
| Styling & Modifiers | `.glassEffect (Liquid Glass)` | modifier | L4 | L1 | L1 | L1 |
| Accessibility, Input & Services | `.accessibilityLabel / Hint / Value / Hidden` | modifier | L4 | L4 | L4 | L4 |
| Accessibility, Input & Services | `.onTapGesture` | modifier | L4 | L3 | L3 | L3 |
| Accessibility, Input & Services | `.onLongPressGesture` | modifier | L4 | L3 | L2 | L3 |
| Accessibility, Input & Services | `DragGesture / MagnificationGesture` | struct | L4 | L1 | L1 | L1 |
| Accessibility, Input & Services | `.onHover` | modifier | L4 | L3 | L3 | L3 |
| Accessibility, Input & Services | `.onKeyPress / KeyPress` | modifier | L4 | L3 | L2 | L2 |
| Accessibility, Input & Services | `.keyboardShortcut` | modifier | L4 | L4 | L4 | L4 |
| Accessibility, Input & Services | `.draggable / .dropDestination` | modifier | L4 | L4 | L4 | L4 |
| Accessibility, Input & Services | `.help (Tooltip)` | modifier | L4 | L3 | L3 | L1 |
| Accessibility, Input & Services | `.disabled` | modifier | L4 | L3 | L3 | L3 |
| Accessibility, Input & Services | `.onSubmit` | modifier | L4 | L3 | L3 | L3 |
| Accessibility, Input & Services | `@Environment(\.openURL)` | environment | L4 | L3 | L3 | L3 |
| Accessibility, Input & Services | `@Environment(\.colorScheme)` | environment | L4 | L4 | L4 | L4 |
| Accessibility, Input & Services | `@Environment(\.layoutDirection)` | environment | L4 | L3 | L3 | L3 |
| Accessibility, Input & Services | `Asset Catalog (.xcassets)` | service | L4 | L3 | L3 | L3 |
| Accessibility, Input & Services | `NativeRepresentable Escape Hatch` | protocol | L4 | L3 | L3 | L1 |

</details>

## Re-Running This Audit

```bash
# Theoretical introspection only (offline, <1s):
python3 Tools/compatibility/audit-compatibility.py

# Full Theoretical + Empirical corpus audit (with live swiftc typechecking):
swift build --product SwiftUI --product Combine
python3 Tools/compatibility/audit-compatibility.py --empirical --fetch \
  --scratch-path .build --swiftc $(which swiftc)
```
