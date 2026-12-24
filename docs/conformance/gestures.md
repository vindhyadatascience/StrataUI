# Gestures, state observation & lifecycle (`gestures.*`)

Platform-neutral conformance cases using `TepGesturesDemoView` (`Examples/TepNativeDemo/TepNativeDemo.swift`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `gestures.lifecycle-task` | `.onAppear { appeared = true }` & `.task { taskStatus = "ready" }` | Both synchronous appear and structured async `.task` run and update rendered text. | harness `gestures` | harness `gestures` | harness `gestures` |
| `gestures.observable-onchange` | `@Observable` model + `.onChange(of: model.count)` | Mutating an `@Observable` property re-renders views and fires `.onChange`. | harness `gestures` | harness `gestures` | harness `gestures` |
| `gestures.tap` | `.onTapGesture { taps += 1 }` | Activating the tap host increments the bound state live. | harness `gestures` (`TepTapGestureHost`) | harness `gestures` (`GtkGestureClick`) | harness `gestures` (`Modifier.clickable`) |
| `gestures.drag-magnification` | `.gesture(DragGesture()...)` & `.gesture(MagnificationGesture()...)` | Drag and pinch/scale gestures attach native recognizers and dispatch live updates. | harness `gestures` (`ManipulationDelta`/`Completed`) | harness `gestures` (`GtkGestureDrag`/`GtkGestureZoom`) | harness `gestures` (`detectDragGestures`/`detectTransformGestures`) |
| `gestures.secondary-drag` | `.onSecondaryDrag(minimumDistance:)` beside a `.contextMenu` (`TepPointerDemoView`) | A drag with the right button reports its button and distance, and opens no menu when it ends. A right click that does not move still opens the menu. | harness `pointer` (moves the real mouse) | not checked | not checked |
| `gestures.scroll-wheel` | `.onScrollWheel` (`TepPointerDemoView`) | Each notch is reported once; towards the user is positive. | harness `pointer` | not checked | not checked |
| `gestures.namespace-focus-storage-timeline` | `@Namespace` + `.matchedGeometryEffect`, `@FocusState`, `@AppStorage`, `.onHover`, `TimelineView` | Persistent namespace IDs, focus binding, persisted toggles, hover, and periodic timeline views mount and render live. | harness `gestures` | harness `gestures` | harness `gestures` |

Entry points: `tepui_demo_create_winui_gestures_session`, `tepui_demo_create_android_gestures_session`.
