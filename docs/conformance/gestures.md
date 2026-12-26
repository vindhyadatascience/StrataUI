# Gestures, state observation & lifecycle (`gestures.*`)

Platform-neutral conformance cases using `TepGesturesDemoView` (`Examples/TepNativeDemo/TepNativeDemo.swift`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `gestures.lifecycle-task` | `.onAppear { appeared = true }` & `.task { taskStatus = "ready" }` | Both synchronous appear and structured async `.task` run and update rendered text. | harness `gestures` | harness `gestures` | harness `gestures` |
| `gestures.observable-onchange` | `@Observable` model + `.onChange(of: model.count)` | Mutating an `@Observable` property re-renders views and fires `.onChange`. | harness `gestures` | harness `gestures` | harness `gestures` |
| `gestures.tap` | `.onTapGesture { taps += 1 }` | Activating the tap host increments the bound state live. | harness `gestures` (`TepTapGestureHost`) | harness `gestures` (`GtkGestureClick`) | harness `gestures` (`Modifier.clickable`) |
| `gestures.pointer` | `.onTapGesture(count: 2)`, `.onTapGesture { point in }`, `.onHover`, `.onContinuousHover` | Two quick clicks run the double tap and one does not; a tap and a hover tell where the pointer is in the view; leaving it is told too. | harness `movingrows` | not checked | not checked |
| `gestures.drag-magnification` | `.gesture(DragGesture()...)` & `.gesture(MagnificationGesture()...)` | Drag and pinch/scale gestures attach native recognizers and dispatch live updates. | harness `gestures` (`ManipulationDelta`/`Completed`) | harness `gestures` (`GtkGestureDrag`/`GtkGestureZoom`) | harness `gestures` (`detectDragGestures`/`detectTransformGestures`) |
| `gestures.secondary-drag` | `.onSecondaryDrag(minimumDistance:)` beside a `.contextMenu` (`TepPointerDemoView`) | A drag with the right button reports its button and distance, and opens no menu when it ends. A right click that does not move still opens the menu. | harness `pointer` (moves the real mouse) | not checked | not checked |
| `gestures.scroll-wheel` | `.onScrollWheel` (`TepPointerDemoView`) | Each notch is reported once; towards the user is positive. The page around the view stays. | harness `pointer` | test `liveWheel` | not checked |
| `gestures.namespace-focus-storage-timeline` | `@Namespace` + `.matchedGeometryEffect`, `@FocusState`, `@AppStorage`, `.onHover`, `TimelineView` | Persistent namespace IDs, focus binding, persisted toggles, hover, and periodic timeline views mount and render live. | harness `gestures` | harness `gestures` | harness `gestures` |

Entry points: `tepui_demo_create_winui_gestures_session`, `tepui_demo_create_android_gestures_session`.

## How it works

TepCore recognizes gestures (`Sources/TepCore/Views/GestureRecognition.swift`); hosts tell of touches.

- **A gesture alone** uses the host's own tap, long press or drag, which for taps also works with a keyboard and a
  screen reader. A long press of another length than 0.5 s is timed by TepCore.
- **`simultaneously`, `sequenced`, `exclusively`** and an app's own `Gesture` with a `body` follow the touch from when the
  finger goes down. A drag after a long press leaves the touch to a scroll view around it until the press was long enough.
- **`MagnifyGesture`, `RotateGesture`** and the older `MagnificationGesture` and `RotationGesture` come from the same two
  fingers. `startAnchor` is always the center.
- **Windows:** a manipulation begins with the first movement, so combined gestures use the host's own recognizer for each kind,
  two at most, and a long press before a drag has to be the host's. Rotation isn't sent yet.
- **`highPriorityGesture`** sees a touch before the views inside, and takes it from them once it has recognized its
  gesture: a tap in place of a button's click, but a click for the button where the gesture is a drag. A drag takes the
  touch as soon as it can't be a tap any more, also with a longer `minimumDistance`. No effect on Windows yet.
- **`including:`** (`GestureMask`): without `.gesture`, touches go on to what is around the view; without `.subviews`, the
  views inside can't be hit, so also not by the mouse pointer.
