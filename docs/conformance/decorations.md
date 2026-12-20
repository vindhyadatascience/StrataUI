# Backgrounds and corners on any view (`decor.*`)

Platform-neutral cases using `TepDecorationDemoView` (`Examples/TepNativeDemo`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `decor.chip` | `Text("Chip").padding(10).background(Color.blue.opacity(0.3)).cornerRadius(8)` | A rounded (8) fill extending 10 px around the text. | harness `decor` | harness `decor` (CSS padding + border-radius) | verified on device |
| `decor.tight` | `Text("Tight").background(Color.green.opacity(0.4)).padding(10)` | The fill hugs the text; the 10 px padding is outside it. | harness `decor` | harness `decor` (margins outside background) | verified on device |
| `decor.card` | `VStack { … }.padding(12).background(.background.secondary).cornerRadius(12)` | Content inset 12 px inside a rounded (12) theme-colored card. | harness `decor` | harness `decor` (`GTK_OVERFLOW_HIDDEN` clip) | verified on device |
| `decor.gradient-direction` | `LinearGradient(startPoint: .leading, endPoint: .trailing)`, `.top`→`.bottom`, `RadialGradient(center: .center, startRadius: 0, endRadius: 20)` | Gradients run from start to end point; a radial gradient's radii are in points. | harness `decor` | harness `decor` (`linear-gradient` / `radial-gradient`) | verified on device |
| `decor.shadow` | `.shadow(color: .black.opacity(0.4), radius: 6, x: 0, y: 4)` on a rounded card; `.shadow(radius: 4)` on a `Circle`; `.shadow(color: .red, radius: 1, x: 2, y: 2)` on text | A blurred, offset shadow in the given color, shaped like the view (rounded card, circle, glyphs). | harness `decor` (composition DropShadow) | harness `decor` (`box-shadow` + `text-shadow`) | verified on device (card/circle elevation + glyph `TextStyle.shadow`) |

Entry points: `tepui_demo_create_winui_decor_session`, `tepui_demo_create_android_decor_session`.

Modifier order matters: TepCore sends `paddingInsideBackground` (padding applied before
`.background`). On WinUI, panels and controls take Background/CornerRadius/Padding directly; text,
images and icons are wrapped in a Border. Only one padding and one background per view are
modeled (nested `.padding().background().padding().background()` keeps the innermost of each).

`.shadow` on WinUI is a composition `DropShadow` on a layer behind the view, with `BlurRadius`
twice SwiftUI's radius. Its mask is the view's background with its corners if it has one,
otherwise the text, image or shape's alpha.
