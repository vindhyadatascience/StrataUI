# Vector drawing, gradients, effects & layout modifiers (`drawing.*`)

Platform-neutral conformance cases using `TepDrawingDemoView` (`Examples/TepNativeDemo/TepNativeDemo.swift`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `drawing.canvas` | `Canvas { context, size in ... }.frame(width: 180, height: 60)` | Vector fill & stroke commands render into a native drawing surface with allocated bounds. | harness `drawing` (`Canvas`) | harness `drawing` (`GtkDrawingArea` Cairo) | harness `drawing` (Compose `Canvas`) |
| `drawing.canvas-content` | `context.draw(Image…, in:)`, `context.draw(Text…, at:, anchor:)`, `clip(to:)`, `translateBy`, `scaleBy`, `.linearGradient` | Pictures, styled text at its anchor, and gradients are drawn; a clip or move applies only to the copy of the context that made it. | harness `canvas` | harness `drawing` | untested |
| `drawing.gradient-foreground` | `.foregroundStyle(LinearGradient(…))`, or another gradient, on a text, a symbol, a bare shape, or a view around them | Each text, symbol and shape is painted with the gradient over its own size. Parts of a text joined with `+` that have a gradient of their own get its first color; so does, on Linux, a text with links or parts in other colors. Titles of controls get the first color. | first color; bare shapes are painted | `gradientForegrounds` | `aGradientColorsATextAndASymbol` |
| `drawing.mesh-gradient` | `MeshGradient(width: 3, height: 2, points: …, colors: …)`, `Circle().fill(MeshGradient(…))` | The colors are where the points are, and what lies between them on SwiftUI's curves. `smoothsColors` and Bézier points count; `colorSpace: .perceptual` mixes as `.device`. | cells of one color | `meshGradients` | device: a mesh gradient |
| `drawing.gradients` | `RadialGradient`, `AngularGradient`, `MeshGradient` | Radial, conic/angular, and bilinear mesh gradients render natively. | harness `drawing` (`RadialGradientBrush` + `Canvas`) | harness `drawing` (CSS radial + Cairo `Canvas`) | harness `drawing` (`Brush.radialGradient` + `Canvas`) |
| `drawing.effects` | `.glassEffect()`, `.blur(radius: 2)`, `.scaleEffect(1.05).rotationEffect(.degrees(2)).offset(x: 4, y: 0)` | Translucent glass card, blur, and affine 2D transforms apply natively. | harness `drawing` (`CompositeTransform` + blur/glass) | harness `drawing` (CSS `transform`, `filter: blur`, glass card) | harness `drawing` (`graphicsLayer`, `Modifier.blur`, translucent M3 glass) |
| `drawing.layout-modifiers` | `.layoutPriority(2)`, `.aspectRatio(2.0)`, `.fixedSize()`, `ViewThatFits`, `GeometryReader`, `.containerRelativeFrame` | Priority, aspect ratio, fixed sizing, viewport geometry, and relative sizing reconcile and render live. | harness `drawing` | harness `drawing` | harness `drawing` |

Entry points: `tepui_demo_create_winui_drawing_session`, `tepui_demo_create_android_drawing_session`.
