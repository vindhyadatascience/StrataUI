import Foundation
import Testing
@testable import TepCore
@testable import TepSwiftData

// `@Model` declarations as apps write them; what the macro must cope with is part of the test.

@Model
final class Trip {
    @Attribute(.unique) var code: String
    var name: String // shown in "lists" { not a brace }
    var startDate = Date(timeIntervalSince1970: 0)
    var notes: String?
    var tags: [String] = ["a}", "\("b" + "{")"]
    var rating: Double = 0
    var kind: Kind = Kind.leisure
    @Relationship(deleteRule: .cascade, inverse: \Stop.trip)
    var stops: [Stop] = []
    @Transient var isSelected = false
    /* var ignored: Int { */
    private(set) var visits: Int = 0

    enum Kind: String, Codable { case leisure, work }

    init(code: String, name: String, notes: String? = nil) {
        self.code = code
        self.name = name
        self.notes = notes
    }

    var title: String { "\(name) (\(code))" }
    static var examples: [String] { ["x"] }
    func visit() { visits += 1 }
}

@Model
public class Stop {
    public var place: String
    var position: Int
    var trip: Trip?
    init(place: String, position: Int, trip: Trip? = nil) {
        self.place = place
        self.position = position
        self.trip = trip
    }
}

/// The inverse is not named on either side.
@Model final class Author {
    var name: String
    var books: [Book]
    init(name: String, books: [Book] = []) { self.name = name; self.books = books }
}

@Model final class Book {
    var title: String
    var author: Author?
    init(title: String) { self.title = title }
}

@ModelActor
actor Importer {
    func add(_ names: [String]) throws {
        for name in names { modelContext.insert(Author(name: name)) }
        try modelContext.save()
    }

    func rename(_ id: PersistentIdentifier, to name: String) throws {
        self[id, as: Author.self]?.name = name
        try modelContext.save()
    }
}

enum NotesV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Note.self] }
    @Model final class Note {
        var body: String
        init(body: String) { self.body = body }
    }
}

enum NotesV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [Note.self] }
    @Model final class Note {
        @Attribute(originalName: "body") var text: String
        var words = 0
        init(text: String) { self.text = text }
    }
}

enum NotesPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [NotesV1.self, NotesV2.self] }
    static var stages: [MigrationStage] {
        [.custom(fromVersion: NotesV1.self, toVersion: NotesV2.self, willMigrate: nil) { context in
            for note in try context.fetch(FetchDescriptor<NotesV2.Note>()) {
                note.words = note.text.split(separator: " ").count
            }
        }]
    }
}

@Suite("SwiftData") @MainActor
final class SwiftDataTests {
    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-data-\(UUID().uuidString)")
    private var live: [Reconciler] = []

    deinit { try? FileManager.default.removeItem(at: directory) }

    private var url: URL { directory.appendingPathComponent("test.store") }

    private func memory(_ types: any PersistentModel.Type...) throws -> ModelContext {
        ModelContext(try ModelContainer(for: Schema(types), configurations: ModelConfiguration(isStoredInMemoryOnly: true)))
    }

    /// Opens the file, runs `body` and closes it again.
    private func reopened<T>(_ body: (ModelContext) throws -> T) throws -> T {
        try body(ModelContext(try ModelContainer(for: Trip.self, configurations: ModelConfiguration(url: url))))
    }

    private func names(_ context: ModelContext, _ predicate: Predicate<Trip>? = nil, by order: [SortDescriptor<Trip>] = []) throws -> [String] {
        try context.fetch(FetchDescriptor(predicate: predicate, sortBy: order)).map(\.name)
    }

    // MARK: Store

    @Test("Values, relationships and edits survive closing the store")
    func persistence() throws {
        try reopened { context in
            let trip = Trip(code: "OSL", name: "Oslo \"north\"\n☃", notes: "n")
            trip.kind = .work
            trip.rating = .infinity
            trip.visit()
            trip.stops = [Stop(place: "Fjord", position: 1), Stop(place: "Park", position: 2)]
            context.insert(trip)
            #expect(context.hasChanges)
            try context.save()
            #expect(!context.hasChanges)
        }
        try reopened { context in
            let trip = try #require(try context.fetch(FetchDescriptor<Trip>()).first)
            #expect(trip.name == "Oslo \"north\"\n☃")
            #expect(trip.kind == .work)
            #expect(trip.rating == .infinity)
            #expect(trip.visits == 1)
            #expect(trip.tags == ["a}", "b{"])
            #expect(trip.startDate == Date(timeIntervalSince1970: 0))
            #expect(trip.stops.map(\.place) == ["Fjord", "Park"])
            #expect(trip.stops.allSatisfy { $0.trip === trip })
            trip.notes = nil
            try context.save()
        }
        try reopened { context in
            let trip = try #require(try context.fetch(FetchDescriptor<Trip>()).first)
            #expect(trip.notes == nil)
            #expect(trip.stops.count == 2)
            context.delete(trip)
            try context.save()
        }
        try reopened { context in
            try #expect(context.fetchCount(FetchDescriptor<Trip>()) == 0)
            try #expect(context.fetchCount(FetchDescriptor<Stop>()) == 0, "cascade")
        }
    }

    @Test("A save cut short by a crash is dropped; damage elsewhere is reported, not erased")
    func recovery() throws {
        try reopened { context in
            context.insert(Trip(code: "A", name: "kept"))
            try context.save()
        }
        let good = try Data(contentsOf: url)
        try (good + Data("{\"put\":[{\"e\":\"Trip\"".utf8)).write(to: url)
        try reopened { context in
            try #expect(names(context) == ["kept"])
            context.insert(Trip(code: "B", name: "after"))
            try context.save()
        }
        try reopened { try #expect(names($0) == ["kept", "after"]) }

        let damaged = Data("garbage\n".utf8) + good
        try damaged.write(to: url)
        #expect(throws: SwiftDataError.self) { try reopened { _ in } }
        try #expect(Data(contentsOf: url) == damaged)
    }

    @Test("A store that is mostly old versions is rewritten when opened")
    func compaction() throws {
        try reopened { context in
            let trip = Trip(code: "A", name: "first")
            context.insert(trip)
            try context.save()
            trip.name = "1100"
            try context.save()
        }
        // The last save over and over, as many edits would leave it. Saving that often here would
        // hold up the main actor, and with it other tests.
        let lines = try Data(contentsOf: url).split(separator: UInt8(ascii: "\n"))
        let last = try #require(lines.last) + Data("\n".utf8)
        let file = try FileHandle(forWritingTo: url)
        try file.seekToEnd()
        try file.write(contentsOf: Data(repeatElement(last, count: 1100).joined()))
        try file.close()
        let before = try Data(contentsOf: url).count
        try reopened { try #expect(names($0) == ["1100"]) }
        try #expect(Data(contentsOf: url).count < before / 100)
        try reopened { try #expect(names($0) == ["1100"]) }
    }

    @Test("A migration plan runs its stage once and renamed properties keep their values")
    func migration() throws {
        let configuration = ModelConfiguration(url: url)
        do {
            let context = ModelContext(try ModelContainer(for: NotesV1.Note.self, configurations: configuration))
            context.insert(NotesV1.Note(body: "three little words"))
            try context.save()
        }
        for expected in [3, 7] {
            let container = try ModelContainer(for: NotesV2.Note.self, migrationPlan: NotesPlan.self, configurations: configuration)
            let context = ModelContext(container)
            let note = try #require(try context.fetch(FetchDescriptor<NotesV2.Note>()).first)
            #expect(note.text == "three little words")
            #expect(note.words == expected)
            note.words = 7
            try context.save()
        }
    }

    // MARK: Context

    @Test("Predicates, sorting, limits and pending changes")
    func fetching() throws {
        let context = try memory(Trip.self)
        for (index, name) in ["Bergen", "Oslo", "Arendal"].enumerated() {
            let trip = Trip(code: "\(index)", name: name)
            trip.rating = Double(index)
            context.insert(trip)
        }
        try #expect(names(context) == ["Bergen", "Oslo", "Arendal"])
        try context.save()
        let minimum = 0.5
        try #expect(names(context, #Predicate { $0.rating > minimum && $0.name.contains("l") }) == ["Oslo", "Arendal"])
        try #expect(names(context, by: [SortDescriptor(\.name)]) == ["Arendal", "Bergen", "Oslo"])
        var page = FetchDescriptor<Trip>(sortBy: [SortDescriptor(\.rating, order: .reverse)])
        page.fetchLimit = 1
        page.fetchOffset = 1
        try #expect(context.fetch(page).map(\.name) == ["Oslo"])
        try context.delete(model: Trip.self, where: #Predicate { $0.name == "Oslo" })
        try #expect(names(context) == ["Bergen", "Arendal"])
        context.rollback()
        try #expect(names(context) == ["Bergen", "Oslo", "Arendal"])
    }

    @Test("Predicates search text as people type it, ignoring case and accents")
    func textSearch() throws {
        let context = try memory(Trip.self)
        for (name, notes) in [("Málaga", nil), ("Tromsø", "near MALAGA (not)"), ("Bergen", "rain")] as [(String, String?)] {
            let trip = Trip(code: name, name: name)
            trip.notes = notes
            context.insert(trip)
        }
        let search = "malaga"
        try #expect(names(context, #Predicate<Trip> { $0.name.localizedStandardContains(search) }) == ["Málaga"])
        try #expect(names(context, #Predicate {
            search.isEmpty || $0.name
                .localizedStandardContains(search) // as "search(" in a list
                || ($0.notes ?? "").localizedStandardContains(search)
        }) == ["Málaga", "Tromsø"])
        try #expect(names(context, #Predicate { $0.notes?.localizedStandardContains("Rain") == true }) == ["Bergen"])
        try #expect(names(context, #Predicate { trip in
            !trip.name.localizedStandardContains(".localizedStandardContains(") && trip.name.localizedStandardContains((search.isEmpty ? search : "BERGEN"))
        }) == ["Bergen"])
        try #expect(names(context, #Predicate { $0.notes != nil && $0.notes!.localizedStandardContains(search) }) == ["Tromsø"])
        // Two inputs, and no model.
        let pair = #Predicate<String, Int> { $0.contains("a") && $1 > 2 }
        try #expect(pair.evaluate("abc", 3))
        let either = #Predicate<Trip, String> { $0.name.localizedStandardContains($1) }
        try #expect(either.evaluate(Trip(code: "", name: "Ærø Ö"), "o"))
        let words = #Predicate<String> { $0.localizedStandardContains("CAF") }
        try #expect(["café", "tea"].filter { try words.evaluate($0) } == ["café"])
    }

    @Test("Rollback restores saved values and forgets new models")
    func rollback() throws {
        let context = try memory(Trip.self)
        let trip = Trip(code: "A", name: "saved")
        context.insert(trip)
        try context.save()
        trip.name = "edited"
        context.insert(Trip(code: "B", name: "new"))
        context.rollback()
        #expect(trip.name == "saved")
        try #expect(names(context) == ["saved"])
        #expect(!context.hasChanges)
    }

    @Test("Both sides of a relationship stay in step")
    func inverses() throws {
        let context = try memory(Author.self) // Book is found through Author
        let (ann, bo) = (Author(name: "Ann"), Author(name: "Bo"))
        context.insert(ann)
        context.insert(bo)
        let book = Book(title: "One")
        book.author = ann // inserts the book as well
        #expect(book.modelContext == context)
        #expect(ann.books == [book])
        bo.books.append(book)
        #expect(ann.books.isEmpty)
        #expect(book.author === bo)
        book.author = nil
        #expect(bo.books.isEmpty)
        bo.books = [book]
        try context.save()
        context.delete(bo)
        #expect(book.author == nil, "nullify")
        try context.save()
        try #expect(context.fetchCount(FetchDescriptor<Book>()) == 1)
    }

    @Test("Saving a second model with the same unique value updates the first")
    func uniqueness() throws {
        let context = try memory(Trip.self)
        let first = Trip(code: "A", name: "old")
        context.insert(first)
        try context.save()
        let second = Trip(code: "A", name: "new")
        second.stops = [Stop(place: "Here", position: 1)]
        context.insert(second)
        try context.save()
        try #expect(names(context) == ["new"])
        #expect(first.name == "new")
        #expect(first.stops.first?.trip === first)
        try #expect(context.fetchCount(FetchDescriptor<Stop>()) == 1)
    }

    @Test("A model actor's saves reach the main context")
    func modelActor() async throws {
        let container = try ModelContainer(for: Author.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let main = container.mainContext
        let importer = Importer(modelContainer: container)
        try await importer.add(["Ann", "Bo"])
        let authors = try main.fetch(FetchDescriptor<Author>())
        #expect(authors.map(\.name) == ["Ann", "Bo"])
        try await importer.rename(authors[0].persistentModelID, to: "Anna")
        main.processPendingChanges()
        #expect(authors[0].name == "Anna")
    }

    @Test("An identifier can be stored and resolved again")
    func identifiers() throws {
        let context = try memory(Author.self)
        let author = Author(name: "Ann")
        context.insert(author)
        try context.save()
        let data = try JSONEncoder().encode(author.persistentModelID)
        let id = try JSONDecoder().decode(PersistentIdentifier.self, from: data)
        #expect((ModelContext(context.container).model(for: id) as? Author)?.name == "Ann")
        context.delete(author)
        try context.save()
        #expect(context.model(for: id).isDeleted)
    }

    // MARK: Views

    private struct TripList: TepCore.View {
        @TepCore.Environment(\.modelContext) private var context
        @Query(filter: #Predicate<Trip> { $0.rating >= 0 }, sort: \.name) private var trips: [Trip]
        var body: some TepCore.View {
            TepCore.VStack {
                TepCore.Button("add") { context.insert(Trip(code: "\(trips.count)", name: "New \(trips.count)")) }
                TepCore.ForEach(trips) { TepCore.Text($0.name) }
            }
        }
    }

    private func texts(_ backend: MockBackend) -> [String?] {
        backend.findWidgets { $0.descriptor.kind == .text }.map(\.descriptor.properties.text)
    }

    @Test("@Query updates the view for inserts, edits and deletes, and the context saves by itself")
    func query() async throws {
        let container = try ModelContainer(for: Trip.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        live.append(reconciler)
        reconciler.mount(TripList().modelContainer(container))
        func settle() async throws {
            try await Task.sleep(for: .milliseconds(20))
            reconciler.flushIfNeeded()
        }
        let add = try #require(backend.findFirst(kind: .button))
        backend.tap(add.handle)
        try await settle()
        backend.tap(add.handle)
        try await settle()
        #expect(texts(backend) == ["New 0", "New 1"])

        let trips = try container.mainContext.fetch(FetchDescriptor<Trip>(sortBy: [SortDescriptor(\.name)]))
        trips[0].name = "Zed"
        try await settle()
        #expect(texts(backend) == ["New 1", "Zed"])
        container.mainContext.delete(trips[1])
        try await settle()
        #expect(texts(backend) == ["Zed"])

        for _ in 0..<100 where container.mainContext.hasChanges { try await Task.sleep(for: .milliseconds(20)) }
        #expect(!container.mainContext.hasChanges)
        try #expect(ModelContext(container).fetch(FetchDescriptor<Trip>()).map(\.name) == ["Zed"])
    }

    @Test("A scene's model container reaches its windows")
    func sceneContainer() throws {
        struct Demo: TepCore.App {
            var body: some TepCore.Scene {
                TepCore.WindowGroup("Demo") { TripList() }.modelContainer(for: Trip.self, inMemory: true) { result in
                    if case .success(let container) = result, container.mainContext.insertedModelsArray.isEmpty {
                        container.mainContext.insert(Trip(code: "S", name: "From setup"))
                    }
                }
            }
        }
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        live.append(reconciler)
        reconciler.mount(app: Demo())
        #expect(texts(backend) == ["From setup"])
    }
}

#if TEPUI_PREVIEW_MACROS
// Compiling is the test: in a preview, a query is a local variable.
#Preview {
    @Previewable @Query(sort: \Trip.name) var trips: [Trip]
    return Text(verbatim: trips.first?.name ?? "none")
}
#endif
