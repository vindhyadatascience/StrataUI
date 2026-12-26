# Animation, transitions and drag and drop (`motion.*`)

Platform-neutral cases using `TepMotionDemoView` (`Examples/TepNativeDemo`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `motion.animation-modifier` | `Text(…).opacity(dimmed ? 0.3 : 1).animation(.easeInOut(duration: 1), value: dimmed)` | Changing the value fades the opacity over 1 s instead of jumping. | harness `motion` (opacity measured mid-fade and after) | harness `motion` (frames in between, then 0.3) | `device_test.py` (screen `motion`) |
| `motion.with-animation` | `withAnimation(.easeInOut(duration: 1)) { showDetails.toggle() }` | Views that move because of the change (the footer below the inserted details) slide to their new place over 1 s. Later changes made without an animation snap. | harness `motion` (implicit `Offset` animation present, then gone) | harness `motion` (batch `animationName` CSS transition) | verified on device (`animateContentSize` on batch animation) |
| `motion.transition` | `if showDetails { Text("Details panel").transition(.scale) }` | Inserted under an animation, the view grows from its center; removed under one, it shrinks away before it disappears. `.opacity` fades, `.slide` moves in from the leading edge and out to the trailing edge. Without an animation it appears and disappears at once. | harness `motion` (insert and remove; the animation itself is not measured) | harness `motion` (insert/remove with transition CSS) | verified on device (insert `.scale`/`.opacity`/`.slide` via `Animatable`) |
| `motion.drag-source` | `Text("Drag me").draggable("tepui payload")` | The view can be dragged to other views and apps, carrying the text. | harness `motion` (`CanDrag`) | harness `motion` (`GtkDragSource`) | verified on device (`Modifier.dragAndDropSource` OS touch drag) |
| `motion.drop-destination` | `.dropDestination(for: String.self) { items, _ in … } isTargeted: { … }` | The view, including the views inside it such as its label, accepts dropped text, links and files. `isTargeted` follows the drag in and out, and the action gets the dropped items. | harness `motion` (`AllowDrop`; items delivered through the renderer's drop path) | harness `motion` (`GtkDropTarget`) | verified on device (`Modifier.dragAndDropTarget` → `Dropped: tepui payload`) |
| `motion.drag-preview` | `.draggable(_:preview:)`, `.onDrag(_:preview:)` (`TepRowDropsDemoView`) | The preview is under the pointer instead of the view itself. | harness `rowdrops` (the picture, and its color on the screen during a drag) | TepCore test `RowDropTests` | not checked |
| `motion.spring-loading` | `Button(…).springLoadingBehavior(.enabled)` (`TepRowDropsDemoView`) | Holding something that is dragged over the button presses it once. Passing over it doesn't, and a drop on it does nothing. | harness `rowdrops` | TepCore test `GTK4LiveRowDropTests` | device test `RowDropsScreen` |
| `motion.drag-items` | `.draggable(item)`, `.draggable(containerItemID:)` in a `.dragContainer(for:)` with `.dragContainerSelection`; `.dropDestination(for: Card.self) { items, session in … }`, `.onDragSessionUpdated`, `.onDropSessionUpdated`, `.dropConfiguration` | Items of the app's own types arrive as themselves, the selected ones together. An item that its container has no answer for can't be dragged. Sessions tell where the drag is over a view and how it ended. A forbidden drop does nothing. | harness `dragitems` (real mouse) | test `liveDragSessions` (real mouse) | `device_test.py` (screen `dragItems`) |

Entry points: `tepui_demo_create_winui_motion_session`, `tepui_demo_create_android_motion_session`.

## How it works

TepCore animates on every platform (`Sources/TepCore/Animation`). A change of state remembers the
`withAnimation`, `withTransaction` or `Binding.animation` around it; `.animation(_:value:)` and
`.transaction` change that for the views inside them. What then differs about a view goes from the old
value to the new one a frame at a time, and hosts only show the frames.

- **Animated:** opacity, offset, rotation, scale, blur, corner radius, shadow, border, frame sizes, padding,
  spacing, colors, gradients, progress and gauges, and the `animatableData` of shapes (`trim` too), views
  and modifiers.
- **Curves:** the eased ones, `timingCurve`, and springs that overshoot. `delay`, `speed`, `repeatCount`,
  `repeatForever`, and the completion of `withAnimation`. An animation that is interrupted goes on from
  where it is; a spring also takes over the speed.
- **`PhaseAnimator`** waits for each phase's animation; **`KeyframeAnimator`** follows its tracks.
- **`.transition`:** the named ones and an app's own `Transition` or `AnyTransition.modifier(active:identity:)`,
  coming in and leaving, with the animation's own curve. On Windows the host shows them: it knows fading,
  scaling and sliding, and fades an app's own. One that comes back before it has left goes on from how it looks.
- **`GeometryEffect`**, `projectionEffect` and `transformEffect` move, turn and scale, and on Android and Linux also
  shear and draw in perspective; Windows leaves those two out. The size is zero until the view has been laid out. A
  finger on Android finds a view that is sheared or in perspective where it would be without that. Linux needs a
  graphics processor for perspective and `rotation3DEffect`; without one, and in the pictures of `ImageRenderer`,
  views only get narrower.
- **`CustomAnimation`** gives the part of the way at each time. What interrupts another animation
  starts from where that is, unless `shouldMerge` says that it goes on with the other's time and state. `velocity` is
  what a spring takes over. Each is asked with a value of 1, the whole way, and not with the value that changes.
- **Texts that count by themselves** need no timer of the app's: `Text(date, style: .timer / .relative / .offset)`,
  `Text(timerInterval:pauseTime:countsDown:showsHours:)`, `Text(.currentDate, format: .stopwatch(startingAt:))` and the
  other `SystemFormatStyle`s, `Text(.durationOffset(to:), format:)`, and any of them within another text; also
  `ProgressView(timerInterval:)`. They change when what they show does, at most about 30 times a second. The words are
  those of SwiftUI, compared with its output in `ClockTextTests`. Differences: years and months have words in English,
  German, French, Spanish, Italian, Portuguese, Dutch, Swedish, Turkish, Japanese, Korean and Chinese, and other languages
  count weeks and days instead; attributes that an app's own format gives to parts of its text are left out; a title given
  as a string, as in `Button("\(date, style: .timer)")`, doesn't count on, but a `Text` in a button's label does.
- **`TimelineView`** follows any `TimelineSchedule`, also an app's own. With `.animation` it is shown in each
  frame, as animations are, or in fewer of them if it has a `minimumInterval`.
- **By the host:** views that slide because others changed. These have an ease-in-out curve and the
  animation's own duration, without its delay, speed or repeats.
- **Not animated:** font sizes, text contents, changes between a system color such as `.primary` and
  another color, and what `@Animatable` (the macro) would synthesize: write `animatableData`.

Drag and drop:

- **Other apps** get a text: a `String` or `URL` as it is, of other items their description. What they drop is read as the wanted type if its representation can read text or the file.
- **`preview:`:** `draggable(_:preview:)` and `onDrag(_:preview:)` show the app's own view under the finger or the pointer.
- **Between rows:** `dropDestination(for:action:)` and `onInsert(of:perform:)` on a `ForEach` in a list or a table tell the place: the upper half of a row is before it, the lower half after it. While there are no rows there is nothing to drop on; put a `dropDestination` on the list for that. A `TableRow` can have `draggable`, `itemProvider`, `dropDestination` and `contextMenu`; its menu opens from what is in the cells.
- **`springLoadingBehavior(.enabled)`:** a button is pressed when something is held over it for 0.7 seconds. Other views don't open by themselves.
- **`WindowDragGesture`:** moves the window on Linux and Windows. On Windows the window follows the mouse until the button is up, and Escape puts it back; it doesn't snap to the edges of the screen as with its title bar. The same goes for `windowBackgroundDragBehavior`. On Android an app can't move its window.
- **Not there yet:** how the pictures of several items lie together, and drops on the buttons of a tab bar.
- **`reorderable()`:** an item dropped on a child with a `dropDestination` of its own is combined with it, wherever on the child it falls; without one it takes the child's place.

WinUI notes:
- The animation of a `withAnimation` call goes with the next batch of changes (`animationName` on the batch). `.animation(_:value:)` goes on the view (`animationName` on the node).
- What the host animates takes the duration of the animation (0.35 s for default curves, 0.5 s for springs).
- The harness checks drag and drop without OS mouse input: it sends items through the renderer's drop path. Reading the `DataPackage` from a real drag (text, link or files) is not run in CI.
