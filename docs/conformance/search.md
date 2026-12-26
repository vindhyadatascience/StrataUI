# Search (`.searchable`)

Platform-neutral cases for `.searchable(text:prompt:)`, using `TepSearchDemoView`
(`Examples/TepNativeDemo`): a `List` of five fruits under a `NavigationStack`, with a
"Matches: n" count above it and `.searchable(text: $query, prompt: "Search fruit")`.

| Case | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- |
| `search.field` | A search field shows the prompt "Search fruit" and takes the available width. | harness `search` | harness `search` (`GtkSearchEntry`) | verified on device |
| `search.content-visible` | The modified view stays visible: "Matches: 5" and all five rows render below the field (strata-637.13: WinUI used to show only the field). | harness `search` | harness `search` (`Matches: 5` + list) | verified on device (`Matches: 5` + 5 fruit rows) |
| `search.filter` | Typing "ap" updates the bound text: "Matches: 3", and only Apple, Apricot and Grape remain. | harness `search` | harness `search` (`ap` → `Matches: 3`, clear → `5`) | verified on device (typed `ap` → `Matches: 3`: Apple, Apricot, Grape) |
| `search.minimized` | With `.searchToolbarBehavior(.minimize)` the field is a button until it is used. | harness `searchbutton` | test `GTK4LiveBarsTests` | device screen `hidingBars` |
| `search.selection` | `searchable(text:selection:)` tells what is selected in the field. | harness `searchbutton` | shared test `TabSidebarTests` | device screen `hidingBars` |
| `search.submit` | Return in the field runs `.onSubmit(of: .search)` with the text as typed so far: "Searched for gr". | harness `search` | not checked | not checked |
| `search.suggestions` | `.searchSuggestions` are over what is found while the field has the focus, if there are any. Return, choosing one or leaving the field puts them away. Choosing one searches for it. | harness `searchsuggestions` | shared test `SearchSuggestionsTests` | shared test `SearchSuggestionsTests` |
| `search.focus` | `.searchFocused` gives the field the focus and takes it back. While someone types, the focus and the cursor stay. | harness `searchsuggestions` | not checked | not checked |
| `textfield.suggestions` | `.textInputSuggestions` open over the page, under the field or above it where there is more room, as wide as it. The field keeps the focus, and choosing one fills it in. On WinUI, Down goes from the field into them, Up from the first one back, and Escape puts them away. | harness `textsuggestions`, `suggestionkeys` | test `GTK4LiveLayoutTests` | device screen |

Entry points: `tepui_demo_create_winui_search_session`, `tepui_demo_create_android_search_session`.

On WinUI the field is an `AutoSuggestBox` above the modified view (a two-row grid). SwiftUI on
macOS puts the field in the toolbar instead; placement (`SearchFieldPlacement`) is not wired yet.
