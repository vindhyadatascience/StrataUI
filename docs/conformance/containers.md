# Containers, adaptive splits & presentations (`containers.*`)

Platform-neutral conformance cases using `TepContainersDemoView` (`Examples/TepNativeDemo/TepNativeDemo.swift`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `containers.layout-and-splits` | `NavigationView`, `Tab` / `TabSection`, `ScrollViewReader`, `OutlineGroup`, `HSplitView` / `VSplitView`, `LazyHStack`, `Layout`, `AnyLayout`, `CGAffineTransform`, `.ignoresSafeArea`, `.refreshable`, `.swipeActions`, `EditButton` / `.onDelete` / `.onMove`, `ShareLink` | Custom `Layout` via `AnyLayout`, horizontal `LazyHStack`, recursive `OutlineGroup`, nested `HSplitView`/`VSplitView`, swipeable `List`, and `TabSection` all mount natively. | harness `containers` (`SplitView` + `ListView` + `NavigationView`) | harness `containers` (`GtkPaned` + `GtkListBox` + `AdwViewStack`) | harness `containers` (`TepComposeConformanceTest`) |
| `containers.long-lists` | `List`, `Section`, `LazyVStack` with a `ForEach` of more than 60 rows | A `List` scrolls. On hosts with `buildsRowsLazily`, only the rows near the viewport are built, and scrolling, jumping to the middle or end, and shortening the data leave no gaps and do not shift the rows in view. A row far out of view is unmounted, so its `@State` starts over. | harness `longlists` | builds every row | builds every row |
| `containers.list-bordered-button` | `Button(…).buttonStyle(.bordered)` as a `List` row | It stays a push button of its own size, level with the other rows' content. | harness `containers` | not checked | not checked |
| `containers.form` | `TepFormDemoView`: `Form` with `Section`s, a `TextField`, a `Button` and more rows than fit | A form scrolls, and its rows are inset from its edges, level with the section headers. Its buttons stay buttons. | harness `form` | not checked | not checked |
| `containers.section-footer` | `Section { … } footer: { … }` in a `Form` or `List` | The footer is a small, secondary note level with the rows; a font or color of its own wins. Outside a list or form it is plain. | harness `form`; TepCore test `SectionFooterStyleTests` | TepCore test `SectionFooterStyleTests` | TepCore test `SectionFooterStyleTests` |
| `containers.layout-labels` | custom `Layout` placing `Button`s and `Text`s with `.lineLimit(1)` | Every child gets its whole natural width: no label is cut short by rounding. | harness `layoutlabels` | not checked | not checked |
| `containers.inspector` | `.inspector(isPresented:)` | Clicking `"Toggle Inspector"` presents `"Inspector Panel"` live. | harness `containers` (`SplitView` pane) | harness `containers` (`AdwOverlaySplitView` / side pane) | harness `containers` (`TepComposeConformanceTest`) |
| `containers.full-screen-cover` | `.fullScreenCover(isPresented:)`, `.fileImporter` / `.fileExporter` | Clicking `"Show Cover"` presents modal `"Full Screen Cover Body"` and dismisses cleanly. | harness `containers` (`ContentDialog`) | harness `containers` (`AdwDialog`) | harness `containers` (`ModalBottomSheet` / `Dialog`) |

Entry points: `tepui_demo_create_winui_containers_session`, `tepui_demo_create_android_containers_session`.
