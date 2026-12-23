# SwiftData

Apple platforms use Apple's SwiftData. On Android, Windows and Linux, `import SwiftData` resolves to
TepUI's implementation (the `SwiftData` product, or `-module-alias SwiftData=TepSwiftData`).

## What works

- `@Model` classes with `@Attribute` (`.unique`, `.ephemeral`, `originalName:`), `@Relationship`
  (inverses, all delete rules), `@Transient` and `#Unique`
- `ModelContainer`, `ModelConfiguration`, `ModelContext`: insert, delete, fetch, save, rollback, autosave
  of the main context, and `didSave` notifications
- `@Query`, `FetchDescriptor`, `SortDescriptor`, `#Predicate`, `.modelContainer(for:)` on views and scenes
- `@ModelActor`; what it saves appears in the main context
- `VersionedSchema` and `SchemaMigrationPlan`. New properties take their default value

## What differs

- **Files are not interchangeable with Apple's.** The store is a journal of JSON transactions in the
  user's data directory. Data does not move between an Apple device and another one.
- **Everything is read into memory** when the container opens, and predicates run in memory. This suits
  thousands of records, not millions. `#Index` has no effect.
- **One process at a time** can open a store. A second one gets an error from `ModelContainer`.
- `persistentModelID` does not change when a model is first saved.
- `#Predicate` accepts `localizedStandardContains` in files that import SwiftData. The other text functions, such as
  `localizedCompare`, work in it only on Apple platforms.

## Not supported

iCloud sync, history (`fetchHistory`), custom `DataStore`s, model subclasses, undo (`undoManager` is
kept but gets no changes), sectioned queries, `.transformable` attributes, and the `animation:` and
`transaction:` arguments of `@Query`, which are accepted and ignored.
