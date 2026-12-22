import Foundation
import SwiftData
import SwiftUI

// Plain SwiftData code: Apple's framework builds it on a Mac, TepUI's drop-in elsewhere.

@Model
public final class Folder {
    @Attribute(.unique) var name: String
    var created: Date = Date.now
    @Relationship(deleteRule: .cascade, inverse: \Memo.folder) var memos: [Memo] = []
    init(name: String) { self.name = name }
}

@Model
final class Memo {
    var text: String
    var isPinned = false
    var folder: Folder?
    @Transient var draft = ""
    init(text: String, folder: Folder? = nil) {
        self.text = text
        self.folder = folder
    }
}

@ModelActor
actor MemoImporter {
    func add(_ texts: [String]) throws {
        for text in texts { modelContext.insert(Memo(text: text)) }
        try modelContext.save()
    }
}

enum MemoSchema: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [Folder.self, Memo.self] }
}

enum MemoPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [MemoSchema.self] }
    static var stages: [MigrationStage] { [] }
}

struct MemoEditor: View {
    @Bindable var memo: Memo
    var body: some View { TextField("Text", text: $memo.text) }
}

struct MemoList: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Memo.text, order: .reverse) private var memos: [Memo]
    @Query(filter: #Predicate<Memo> { $0.isPinned }) private var pinned: [Memo]
    @Query private var folders: [Folder]

    init(search: String) {
        _memos = Query(filter: #Predicate { search.isEmpty || $0.text.contains(search) }, sort: [SortDescriptor(\.text)])
    }

    var body: some View {
        List {
            ForEach(memos) { MemoEditor(memo: $0) }
                .onDelete { for index in $0 { context.delete(memos[index]) } }
        }
        .toolbar { Button("Add \(pinned.count) \(folders.count)") { context.insert(Memo(text: "New")) } }
    }
}

struct MemoApp: App {
    let container: ModelContainer = {
        let schema = Schema([Folder.self, Memo.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do { return try ModelContainer(for: schema, migrationPlan: MemoPlan.self, configurations: [configuration]) }
        catch { fatalError("\(error)") }
    }()

    var body: some Scene {
        WindowGroup { MemoList(search: "") }.modelContainer(container)
        WindowGroup("Other", id: "other") { MemoList(search: "a") }.modelContainer(for: [Folder.self, Memo.self], inMemory: true)
    }
}

#Preview {
    let container = try! ModelContainer(for: Memo.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    container.mainContext.insert(Memo(text: "Preview"))
    return MemoList(search: "").modelContainer(container)
}
