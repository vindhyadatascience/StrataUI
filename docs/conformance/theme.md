# Theme-following styles (`theme.*`)

Platform-neutral cases using `StrataThemeDemoView` (`Examples/StrataNativeDemo`). Each must look
right in both Light and Dark Mode; run it in each.

| Case | Expectation (SwiftUI) | WinUI 3 | Android |
| --- | --- | --- | --- |
| `theme.secondary-text` | `.foregroundStyle(.secondary)` / `.tertiary` text is a dimmer shade of the theme's text color, legible on its background. | harness `theme` (TextFillColorSecondary/Tertiary) | not run |
| `theme.backgrounds` | `.background` and `.background.secondary` fills match the theme's window and grouped-content backgrounds (dark in Dark Mode). | harness `theme` (SolidBackgroundFillColorBase/Secondary) | not run |
| `theme.material` | `.thinMaterial` (any material) is a translucent fill of the theme, not light grey in Dark Mode. | harness `theme` (AcrylicInAppFillColorDefault) | not run |
| `theme.separator` | `.separator` is the theme's divider color. | harness `theme` (DividerStrokeColorDefault) | not run |
| `theme.switch` | Switching between light and dark while the app runs recolors secondary text, backgrounds, materials, separators and `Divider` to the new theme. | harness `theme` (flips the window's theme) | not run |

Entry points: `strata_demo_create_winui_theme_session`, `strata_demo_create_android_theme_session`.

StrataCore tags these colors with semantic cases (`ColorValue.Semantic` `.secondary`,
`.background`, `.secondaryBackground`, `.tertiaryBackground`, `.material`, `.separator`); their RGB
is only a light-theme fallback. On WinUI they travel as `theme:<FluentBrushKey>`. Other backends
still use the light RGB. Brushes follow a live theme switch only after the next update
(strata-637.18). Material thickness levels share one brush.
