# Animation, transitions and drag and drop (`motion.*`)

Platform-neutral cases using `TepMotionDemoView` (`Examples/TepNativeDemo`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `motion.animation-modifier` | `Text(…).opacity(dimmed ? 0.3 : 1).animation(.easeInOut(duration: 1), value: dimmed)` | Changing the value fades the opacity over 1 s instead of jumping. | harness `motion` (opacity measured mid-fade and after) | harness `motion` (CSS `transition: opacity`) | verified on device (`animateFloatAsState` tween) |
| `motion.with-animation` | `withAnimation(.easeInOut(duration: 1)) { showDetails.toggle() }` | Views that move because of the change (the footer below the inserted details) slide to their new place over 1 s. Later changes made without an animation snap. | harness `motion` (implicit `Offset` animation present, then gone) | harness `motion` (batch `animationName` CSS transition) | verified on device (`animateContentSize` on batch animation) |
| `motion.transition` | `if showDetails { Text("Details panel").transition(.scale) }` | Inserted under an animation, the view grows from its center; removed under one, it shrinks away before it disappears. `.opacity` fades, `.slide` moves in from the leading edge and out to the trailing edge. Without an animation it appears and disappears at once. | harness `motion` (insert and remove; the animation itself is not measured) | harness `motion` (insert/remove with transition CSS) | verified on device (insert `.scale`/`.opacity`/`.slide` via `Animatable`) |
| `motion.drag-source` | `Text("Drag me").draggable("tepui payload")` | The view can be dragged to other views and apps, carrying the text. | harness `motion` (`CanDrag`) | harness `motion` (`GtkDragSource`) | verified on device (`Modifier.dragAndDropSource` OS touch drag) |
| `motion.drop-destination` | `.dropDestination(for: String.self) { items, _ in … } isTargeted: { … }` | The view, including the views inside it such as its label, accepts dropped text, links and files. `isTargeted` follows the drag in and out, and the action gets the dropped items. | harness `motion` (`AllowDrop`; items delivered through the renderer's drop path) | harness `motion` (`GtkDropTarget`) | verified on device (`Modifier.dragAndDropTarget` → `Dropped: tepui payload`) |

Entry points: `tepui_demo_create_winui_motion_session`, `tepui_demo_create_android_motion_session`.

WinUI notes:
- The animation of a `withAnimation` call goes with the next batch of changes (`animationName` on the batch). `.animation(_:value:)` goes on the view (`animationName` on the node).
- Durations come from the animation (`.easeInOut(duration:)`, `.spring(duration:)`, …). Default curves take 0.35 s and springs 0.5 s; all run as ease-in-out, with no spring overshoot.
- Only opacity changes and position changes animate. Size, color, and other property changes jump.
- `withTransaction` doesn't carry its animation yet: use `withAnimation`.
- The harness checks drag and drop without OS mouse input: it sends items through the renderer's drop path. Reading the `DataPackage` from a real drag (text, link or files) is not run in CI.
