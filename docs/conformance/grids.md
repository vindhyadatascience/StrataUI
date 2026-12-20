# Grid and table evaluation cases (`grid.*`)

Platform-neutral cases for `Grid`/`GridRow`, `LazyVGrid`/`LazyHGrid` with `GridItem` sizes, and
`Table`. Each case states what SwiftUI renders. All cases live in `TepGridDemoView`
(`Examples/TepNativeDemo/TepNativeDemo.swift`):

| Target | Session export | How to run |
| --- | --- | --- |
| WinUI 3 (desktop) | `tepui_demo_create_winui_grid_session` | `TepWinUI.Harness --scenario grid` (automated; measures positions) |
| Linux GTK4 (desktop) | `TepGridDemoView`, `TepTableDemoView` (`TepApp`) | `GTK4Harness --scenario grid` and `--scenario table` |
| Android phone / tablet / desktop | `tepui_demo_create_android_grid_session` | `Examples/AndroidDemo`: `TepJniBridge.createSession("tepui_demo_create_android_grid_session")` |

| Case | SwiftUI source | Expected (all form factors) |
| --- | --- | --- |
| `grid.columns-align` | `Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) { GridRow { Text("Key"); Text("Value") }; Divider(); GridRow { Text("A much longer key"); Text("1") } }` | Columns line up across rows. Column 1 is as wide as "A much longer key", and column 2 starts 12pt after it, in every row. The Divider is visible and spans the grid's width without widening it. |
| `grid.lazy.flexible-3` | `LazyVGrid(columns: [3 × GridItem(.flexible())], spacing: 8) { 7 × Text("Cell n") }.frame(width: 300)` | 3 equal columns ((300 − 2·8)/3 ≈ 94.7pt), so cells sit about 102.7pt apart. Cells flow row by row (1-3, 4-6, 7), centered in their columns. |
| `grid.lazy.adaptive` | `LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 8) { 5 × Text("Tile n") }.frame(width: 300)` | As many columns of at least 80pt as fit: 3. Tiles 1-3 are on the first row, and tile 4 wraps. |
| `grid.table.columns` | `Table(files) { TableColumn("Name", value: \.name); TableColumn("Kind", value: \.kind) }` | A header row with "Name" and "Kind". Each cell is leading-aligned under its column's header. |
| `grid.table.select` | `Table(…, selection: $selection)`, then click the gamma.mov row | The row is highlighted and `selection` becomes its id ("Selected: c"). |
| `grid.table.sort` | `Table(…, sortOrder: $sortOrder)`, then click "Name" twice | The first click sorts ascending by name (alpha, beta, gamma) and the second descending. The sorted column shows a direction indicator. |
| `table.window` | `Table(1000 rows, …).frame(height: 300)` (`TepTableDemoView`), then scroll to the middle | The table scrolls over all 1,000 rows, but only a window of about 50 rows exists at a time. Scrolling to the middle shows the rows there (Item 500). |
| `table.keyboard` | Click row 0, press Down twice, then End | The selection and keyboard focus move to row 2, then to row 999, which scrolls into view. Space or Enter toggles the focused row. |
| `table.columns` | `TableColumn("Kind", …).customizationID("kind").defaultVisibility(.hidden)` with `Table(…, columnCustomization: $columns)` | Kind starts hidden. The header's column menu (right-click) lists Name, Size and Kind with checkmarks for the shown ones; checking Kind shows the column. |
| `table.width` | `TableColumn("Size") { … }.width(90)` | Size is 90pt wide; columns without a width share the rest. Rows have separators. |

Per-form-factor notes:
- **Phone:** SwiftUI shows a `Table` in compact width as a single-column list of its first
  column. On Android phone, judge `grid.table.columns` by that rule: only the first column is shown.
- **Tablet / desktop:** a full multi-column table with a header, as above.

## Scorecard

| Case | WinUI 3 | GTK4 (Linux) | Android phone | Android tablet | Android desktop |
| --- | --- | --- | --- | --- | --- |
| `grid.columns-align` | pass | pass (`GTK4Harness --scenario grid`, `GtkGrid`) | pass | pass (verified at 832dp + Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `grid.lazy.flexible-3` | pass | pass (`GTK4Harness --scenario grid`, `GtkGrid`) | pass | pass (verified at 832dp + Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `grid.lazy.adaptive` | pass | pass (`GTK4Harness --scenario grid`, `GtkGrid`) | pass | pass (verified at 832dp + Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `grid.table.columns` | pass | pass (`GTK4Harness --scenario grid`) | pass (compact collapsed rows) | pass (verified at 832dp + Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `grid.table.select` | pass | pass (`GTK4Harness --scenario grid`) | pass (tableRow click) | pass (verified at 832dp + Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `grid.table.sort` | pass | pass (`GTK4Harness --scenario grid`) | pass (clickable headers + indicator) | pass (verified at 832dp + Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `table.window` | pass | pass (`GTK4Harness --scenario table`, 50/1000 rows) | pass (verified on device; scrolled to Item 95–101 over 1,000 rows) | pass (verified at 832dp + Robolectric `w860dp`) | pass (Robolectric `w1280dp`) |
| `table.keyboard` | pass | pass (`GTK4Harness --scenario table`, Down/End nav) | not applicable on phone (row tap selection verified) | pass (verified at 832dp `End` → Item 999 + Robolectric `w860dp`) | pass (Robolectric `w1280dp`: Down×2, End → 999, Space) |
| `table.columns` | pass | pass (`GTK4Harness --scenario table`, Columns menu) | pass (verified on device; Columns menu toggles `Kind`) | pass (verified at 832dp + Robolectric `w860dp`, 48dp target) | pass (Robolectric `w1280dp` + right-click header menu) |
| `table.width` | pass | pass (`GTK4LiveBackendTests` + `GTK4Harness`) | pass (verified on device; fixed `Size` 90dp width) | pass (verified at 832dp + Robolectric `w860dp`; fixed 90dp `Size`) | pass (Robolectric `w1280dp`; fixed 90dp `Size`) |

For backends: `LazyVGrid`/`LazyHGrid` now send `gridColumnSpecs` (one entry per `GridItem`:
`fixed:<n>`, `flexible:<min>:<max>`, `adaptive:<min>:<max>`, where `inf` means unbounded). `Grid`
sends `gridHorizontalSpacing` next to `spacing` (vertical). `Table` sends `sortColumnIndex` and
`sortAscending`. A header click sends `doubleChanged` with the column index. A row click sends
`click` on the `tableRow`.

`Table` also sends `totalRowCount` and the materialized window `visibleRowStart` / `visibleRowEnd`,
`tableColumnWidths` / `tableColumnMinWidths` per shown column (0 = shares the free width),
`tableSelectionMode` (`single` / `multiple`), and, with `columnCustomization:`, every customizable
column as `tableColumnIDs` / `tableColumnTitles` / `tableColumnShown`. Backends send these commands
back as `textChanged` on the table:
- `window:<first row>` to move the window as the table scrolls (Swift clamps it to the table);
- `select:<row>` to select exactly that row, by its index in the whole sorted table (arrow keys);
- `column:<customizationID>` to show or hide a column.

`selectionChanged` on the table also takes an index into the whole table. The `table` scenario
(`TepTableDemoView`, `tepui_demo_create_winui_table_session`) checks the `table.*` cases.
