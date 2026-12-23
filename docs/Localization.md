# Localization

Apps written for SwiftUI need no changes: string literals given to `Text`, `Button`, `navigationTitle`
and the like are keys, `String` variables are shown as they are, and `String(localized:)` and
`LocalizedStringResource` work off Apple platforms too.

Translations are read at run time from string catalogs (`.xcstrings`) and from `.strings` and
`.stringsdict` files in `.lproj` folders. In a SwiftPM package, list the folder that has them:

```swift
.executableTarget(name: "MyApp", resources: [.process("Resources")])
```

Text that names no bundle is looked up in the main bundle, then in the resource bundles next to the
executable, so code from an Xcode project finds its strings after the move to a package.

- **Language.** The user's languages in order, from the system on Android and Windows and from
  `LANGUAGE`, `LC_ALL`, `LC_MESSAGES` and `LANG` on Linux (`LANGUAGE=es swift run` to try one). `es-MX` finds
  `es`. A key without a translation falls back to the source language, then to the key.
- **Values.** Plural and device variations, substitutions and positional arguments work. Numbers are
  formatted as SwiftUI does: `Text("\(1234.5)")` shows `1,234.500000`; use `format:` or `specifier:`.
- **Right to left.** `layoutDirection` follows the app's language, and GTK mirrors its widgets.

- **Generated names.** For `String(localized: .welcomeTitle)`, add the `TepResourceSymbols` plugin; see
  [Getting started](GettingStarted.md#colorsearchbox-imagetruck-and-stringlocalized-welcometitle).

## Limits

- `.environment(\.locale, _)` translates `Text`, not titles given as strings to controls and modifiers.
- `NSLocalizedString` is Foundation's own, which off Apple reads `.strings` but not catalogs.
- Markdown in keys is shown as written. Chart labels and `SharePreview` titles are not translated.
- Windows does not mirror its layout yet, nor does setting `\.layoutDirection` on part of an app.
