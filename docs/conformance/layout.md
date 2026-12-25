# Layout evaluation cases (`layout.*`)

Platform-neutral cases for SwiftUI stack layout along the main axis: `Spacer`, flexible views
and compression. Each case states what SwiftUI renders. Every backend is scored against the
same expectation. All cases live in one view, `TepSpacerDemoView`
(`Examples/TepNativeDemo/TepNativeDemo.swift`):

| Target | Session export | How to run |
| --- | --- | --- |
| WinUI 3 (desktop) | `tepui_demo_create_winui_spacer_session` | `TepWinUI.Harness --scenario spacer` (automated; measures positions) |
| Linux GTK4 (desktop) | `TepSpacerDemoView` (`TepApp`) | `GTK4Harness --scenario spacer` (automated; measures `gtk_widget_compute_bounds`) |
| Android phone / tablet / desktop | `tepui_demo_create_android_spacer_session` | `Examples/AndroidDemo`: `TepJniBridge.createSession("tepui_demo_create_android_spacer_session")` |

Every case sits inside `VStack(alignment: .leading, spacing: 16) { ... }.padding(16)`. A
"row" below is that VStack's content width.

| Case | SwiftUI source | Expected (all form factors) |
| --- | --- | --- |
| `layout.spacer.push-trailing` | `HStack { Text("Leading"); Spacer(); Text("Trailing") }` | "Leading" starts at the row's leading edge, "Trailing" ends at its trailing edge. |
| `layout.spacer.center-between` | `HStack { Spacer(); Text("Centered by spacers"); Spacer() }` | The text is centered in the row: the two Spacers split the free space equally. |
| `layout.flexible.textfield-fills-row` | `HStack { Text("Name"); TextField("Flexible field", text:) }` | The field starts after the label and fills the rest of the row. |
| `layout.flexible.equal-max-width` | `HStack { Button("Half A"){}.frame(maxWidth: .infinity); Button("Half B"){}.frame(maxWidth: .infinity) }` | The two buttons have equal widths that together fill the row (minus spacing). |
| `layout.spacer.min-length` | `HStack(spacing: 0) { Text("Cramped label that is wide"); Spacer(minLength: 40); Text("B") }.frame(width: 160)` | The row stays within 160pt. There's a gap of at least 40pt before "B", and the long label wraps onto more lines instead of pushing "B" out. |
| `layout.spacer.push-footer` | `VStack { Text("Top"); Spacer(); Text("Footer") }.frame(height: 160)` | "Footer" sits at the bottom of the 160pt box, so its bottom is 160pt below the top of "Top". |
| `layout.frame.center` | `Text("Framed center").padding(8).frame(width: 220, height: 60)` | The frame is 220×60 with the padding inside it, and the text is centered in it. |
| `layout.frame.alignment` | `Text("Framed leading").frame(width: 220, height: 40, alignment: .leading)` | The text starts at the frame's leading edge and is centered vertically. |
| `layout.frame.padding` | `VStack { … }.padding(.leading, 30).frame(width: 150)` | 150 wide with the padding in it: the content has 120. The same for colors, controls and `minWidth`. Padding after the frame is around it: `.frame(width: 40).padding(2).background(…)` is 44 wide. |
| `layout.frame.stack` | `VStack(alignment: .leading) { … }.frame(width: 200)` with narrower children | The children line up with each other, and the frame's alignment places them as one block: centered here. The same for `maxWidth: .infinity` and for an `HStack` in a higher frame. |
| `layout.fixed-size.stack` | `HStack { Text(…); buttons.fixedSize(horizontal: true, vertical: false) }` in a narrow frame | The buttons keep their natural width and the text gives way. |
| `layout.spacer.priority` | `VStack(spacing: 0) { Color.red; Spacer(minLength: 20) }.frame(width: 40, height: 100)` | The color is 80 tall: a Spacer gets only what the other views leave, and at least its minimum. Two colors share those 80. A view with a maximum width leaves the rest to the Spacer. Measured on macOS 15.8.2, apart from the maximum. |
| `layout.aspect-ratio.spacer` | `VStack { Canvas { … }.aspectRatio(1, contentMode: .fit); Spacer() }.frame(width: 120, height: 200)` | The canvas is 120×120 and the Spacer has the rest. The same in an HStack, and around a GeometryReader or a container of such a view. |
| `layout.aspect-ratio.share` | `VStack { Color.green.aspectRatio(1, contentMode: .fit); Color.orange }.frame(width: 120, height: 200)` | The first view fits its half: 100×100. |
| `layout.aspect-ratio.frame` | `Color.red.aspectRatio(1, contentMode: .fit).frame(width: 120, height: 60)` | 60×60, centered in the frame. |
| `layout.aspect-ratio.scroll` | `ScrollView { Canvas { … }.aspectRatio(2, contentMode: .fit) }` | As wide as the ScrollView and half as high. |
| `layout.overlay.fits` | `Canvas { … }.aspectRatio(1, contentMode: .fit).overlay(alignment: .leading) { Meter() }` | The view alone decides the size. A meter that takes all the height on offer is as tall as the view, also after the view gets smaller. |
| `layout.overlay.larger` | `Color.red.frame(width: 40, height: 20).overlay { Color.green.frame(width: 60, height: 60) }` | The overlay is drawn whole, past the view's edges by its alignment, and moves nothing. |
| `layout.overlay.text` | `Color.red.frame(width: 80, height: 60).overlay { Text("Several words here") }` | The text wraps at the view's width. A background behind a text is as large as the text. |

Also implied by the cases above, and checked on WinUI:
- A stack containing a `Spacer` takes all the length offered **along its axis only**. An HStack
  with a Spacer is full-width but not full-height.
- A window centers content that isn't greedy. A screen whose root VStack has a Spacer fills the
  window's height.

## Scorecard

| Case | WinUI 3 | GTK4 (Linux) | Android phone | Android tablet | Android desktop |
| --- | --- | --- | --- | --- | --- |
| `layout.spacer.push-trailing` | pass | pass (`GTK4Harness --scenario spacer`) | pass (device + Robolectric `w360dp`) | pass (Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `layout.spacer.center-between` | pass | pass (`GTK4Harness --scenario spacer`) | pass (device + Robolectric `w360dp`) | pass (Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `layout.flexible.textfield-fills-row` | pass | pass (`GTK4Harness --scenario spacer`) | pass (device + Robolectric `w360dp`) | pass (Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `layout.flexible.equal-max-width` | pass | pass (`GTK4Harness --scenario spacer`) | pass (device + Robolectric `w360dp`) | pass (Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `layout.spacer.min-length` | pass | pass (`GTK4Harness --scenario spacer`) | pass (device + Robolectric `w360dp`) | pass (Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `layout.spacer.push-footer` | pass | pass (`GTK4Harness --scenario spacer`) | pass (device + Robolectric `w360dp`) | pass (Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `layout.frame.center` | pass | pass (`GTK4Harness --scenario spacer`) | pass (device + Robolectric `w360dp`) | pass (Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `layout.frame.alignment` | pass | pass (`GTK4Harness --scenario spacer`) | pass (device + Robolectric `w360dp`) | pass (Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `layout.spacer.priority` | pass (`TepWinUI.Harness --scenario spacerpriority`) | not checked | not checked | not checked | not checked |
| `geometry.position.reader` (`GeometryProxy.frame(in:)` in the window and in a `.coordinateSpace`, also after a move) | pass (`TepWinUI.Harness --scenario positions`) | not checked | not checked | not checked | not checked |
| `geometry.position.guide` (an `AlignmentID` guide in a stack, a Layout stack, an overlay, a background or a frame) | pass (`TepWinUI.Harness --scenario positions`) | not checked | not checked | not checked | not checked |
| `geometry.position.scroll` (a position follows the scroll view around it) | pass (`TepWinUI.Harness --scenario positions`) | not checked | not checked | not checked | not checked |
| `layout.aspect-ratio.*` | pass (`TepWinUI.Harness --scenario aspectratio`) | pass (`GTK4LiveBackendTests`, `aspectRatios`) | pass (device, screen `ratios`) | not checked | not checked |
| `layout.overlay.*` | pass (`TepWinUI.Harness --scenario overlaysizes`) | pass (`GTK4LiveBackendTests`, `liveLayoutCases`) | pass (device, screen `layoutCases`) | not checked | not checked |
| `layout.frame.padding` | pass (`TepWinUI.Harness --scenario paddedframes`) | pass (`GTK4LiveBackendTests`, `liveLayoutCases`) | pass (device, screen `layoutCases`) | not checked | not checked |
| `layout.frame.stack` | pass (`TepWinUI.Harness --scenario stackframes`) | pass (`GTK4LiveBackendTests`, `liveLayoutCases`) | pass (device, screen `layoutCases`) | not checked | not checked |
| `layout.fixed-size.stack` | pass (`TepWinUI.Harness --scenario fixedsize`) | pass (`GTK4LiveBackendTests`, `liveLayoutCases`) | pass (device, screen `layoutCases`) | not checked | not checked |

For the overlay cases, Linux and Android check only the center alignment of a larger overlay, not a
meter in a view that gets smaller, nor the size of a background behind a text.

WinUI results come from the live harness on Windows 11 (`TepStackLayoutPanel`). GTK4 results come
from `GTK4Harness --scenario spacer` and `--scenario layout` under `G_DEBUG=fatal-criticals xvfb-run`
measuring allocated pixel bounds via `gtk_widget_compute_bounds` (alongside `GTK4LiveBackendTests`).
Android phone, tablet (`w860dp-h800dp`), and desktop (`w1280dp-h800dp`) results are verified in CI
by `TepComposeConformanceTest` (Robolectric + Compose UI Test) and live on Galaxy A17.
