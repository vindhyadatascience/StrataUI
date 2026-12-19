# Grid and table evaluation cases (`grid.*`)

Platform-neutral cases for `Grid`/`GridRow`, `LazyVGrid`/`LazyHGrid` with `GridItem` sizes, and
`Table`. Each case states what SwiftUI renders. All cases live in `StrataGridDemoView`
(`Examples/StrataNativeDemo/StrataNativeDemo.swift`):

| Target | Session export | How to run |
| --- | --- | --- |
| WinUI 3 (desktop) | `strata_demo_create_winui_grid_session` | `StrataWinUI.Harness --scenario grid` (automated; measures positions) |
| Android phone / tablet / desktop | `strata_demo_create_android_grid_session` | `Examples/AndroidDemo`: `StrataJniBridge.createSession("strata_demo_create_android_grid_session")` |

| Case | SwiftUI source | Expected (all form factors) |
| --- | --- | --- |
| `grid.columns-align` | `Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) { GridRow { Text("Key"); Text("Value") }; Divider(); GridRow { Text("A much longer key"); Text("1") } }` | Columns line up across rows. Column 1 is as wide as "A much longer key", and column 2 starts 12pt after it, in every row. The Divider is visible and spans the grid's width without widening it. |
| `grid.lazy.flexible-3` | `LazyVGrid(columns: [3 × GridItem(.flexible())], spacing: 8) { 7 × Text("Cell n") }.frame(width: 300)` | 3 equal columns ((300 − 2·8)/3 ≈ 94.7pt), so cells sit about 102.7pt apart. Cells flow row by row (1-3, 4-6, 7), centered in their columns. |
| `grid.lazy.adaptive` | `LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 8) { 5 × Text("Tile n") }.frame(width: 300)` | As many columns of at least 80pt as fit: 3. Tiles 1-3 are on the first row, and tile 4 wraps. |
| `grid.table.columns` | `Table(files) { TableColumn("Name", value: \.name); TableColumn("Kind", value: \.kind) }` | A header row with "Name" and "Kind". Each cell is leading-aligned under its column's header. |
| `grid.table.select` | `Table(…, selection: $selection)`, then click the gamma.mov row | The row is highlighted and `selection` becomes its id ("Selected: c"). |
| `grid.table.sort` | `Table(…, sortOrder: $sortOrder)`, then click "Name" twice | The first click sorts ascending by name (alpha, beta, gamma) and the second descending. The sorted column shows a direction indicator. |

Per-form-factor notes:
- **Phone:** SwiftUI shows a `Table` in compact width as a single-column list of its first
  column. On Android phone, judge `grid.table.columns` by that rule: only the first column is shown.
- **Tablet / desktop:** a full multi-column table with a header, as above.

## Scorecard

| Case | WinUI 3 | Android phone | Android tablet | Android desktop |
| --- | --- | --- | --- | --- |
| `grid.columns-align` | pass | pass | not run | not run |
| `grid.lazy.flexible-3` | pass | pass | not run | not run |
| `grid.lazy.adaptive` | pass | pass | not run | not run |
| `grid.table.columns` | pass | pass | not run | not run |
| `grid.table.select` | pass | pass (tableRow click) | not run | not run |
| `grid.table.sort` | pass | pass (clickable headers + indicator) | not run | not run |

For backends: `LazyVGrid`/`LazyHGrid` now send `gridColumnSpecs` (one entry per `GridItem`:
`fixed:<n>`, `flexible:<min>:<max>`, `adaptive:<min>:<max>`, where `inf` means unbounded). `Grid`
sends `gridHorizontalSpacing` next to `spacing` (vertical). `Table` sends `sortColumnIndex` and
`sortAscending`. A header click sends `doubleChanged` with the column index. A row click sends
`click` on the `tableRow`.
