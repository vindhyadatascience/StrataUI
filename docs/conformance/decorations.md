# Backgrounds and corners on any view (`decor.*`)

Platform-neutral cases using `StrataDecorationDemoView` (`Examples/StrataNativeDemo`).

| Case | SwiftUI source | Expectation | WinUI 3 | Android |
| --- | --- | --- | --- | --- |
| `decor.chip` | `Text("Chip").padding(10).background(Color.blue.opacity(0.3)).cornerRadius(8)` | A rounded (8) fill extending 10 px around the text. | harness `decor` | verified on device |
| `decor.tight` | `Text("Tight").background(Color.green.opacity(0.4)).padding(10)` | The fill hugs the text; the 10 px padding is outside it. | harness `decor` | verified on device |
| `decor.card` | `VStack { … }.padding(12).background(.background.secondary).cornerRadius(12)` | Content inset 12 px inside a rounded (12) theme-colored card. | harness `decor` | verified on device |

Entry points: `strata_demo_create_winui_decor_session`, `strata_demo_create_android_decor_session`.

Modifier order matters: StrataCore sends `paddingInsideBackground` (padding applied before
`.background`). On WinUI, panels and controls take Background/CornerRadius/Padding directly; text,
images and icons are wrapped in a Border. Only one padding and one background per view are
modeled (nested `.padding().background().padding().background()` keeps the innermost of each).
