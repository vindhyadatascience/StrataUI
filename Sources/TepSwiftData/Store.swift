// The file behind a container: a journal with one JSON transaction per line. A save appends a
// line, so it is all there or, after a crash, cut short and dropped at the next open. Records are
// kept in memory; opening rewrites the file once most of it is out of date.

import Foundation
#if os(Windows)
import WinSDK
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(Android)
import Android
#endif

struct Record: Codable {
    var entity: String
    var key: String
    var order: Int
    /// Each property as JSON. Fields the schema does not know are kept.
    var fields: [String: String]

    enum CodingKeys: String, CodingKey { case entity = "e", key = "k", order = "o", fields = "f" }

    func value(of property: Schema.PropertyMetadata) -> String? {
        fields[property.name] ?? property.metadata?.originalName.flatMap { fields[$0] }
    }
}

struct StoreTransaction: Codable {
    var schema: Schema.Version?
    var put: [Record] = []
    var delete: [Key] = []

    struct Key: Codable, Hashable {
        var entity: String
        var key: String
        enum CodingKeys: String, CodingKey { case entity = "e", key = "k" }
    }
}

enum FieldCoding {
    private static let infinity = "Infinity", minusInfinity = "-Infinity", nan = "NaN"

    static func encode<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        encoder.nonConformingFloatEncodingStrategy = .convertToString(
            positiveInfinity: infinity, negativeInfinity: minusInfinity, nan: nan
        )
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }

    static func decode<T: Decodable>(_ type: T.Type, from field: String) throws -> T {
        let decoder = JSONDecoder()
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(
            positiveInfinity: infinity, negativeInfinity: minusInfinity, nan: nan
        )
        return try decoder.decode(type, from: Data(field.utf8))
    }
}

final class Store: @unchecked Sendable {
    let url: URL?
    let allowsSave: Bool
    private let lock = NSRecursiveLock()
    private var records: [String: [String: Record]] = [:]
    private var nextOrder = 0
    private var file: FileHandle?
    private var fileLock: FileLock?
    private var contexts: [ObjectIdentifier: () -> ModelContext?] = [:]
    private var _schemaVersion: Schema.Version?

    private static let openStoresLock = NSLock()
    nonisolated(unsafe) private static var openStores: [String: () -> Store?] = [:]

    /// The store at `url`, shared by every container of this process that uses it.
    static func open(_ url: URL?, allowsSave: Bool) throws -> Store {
        guard let url else { return try Store(url: nil, allowsSave: allowsSave) }
        let path = url.standardizedFileURL.path
        return try openStoresLock.withLock {
            if let store = openStores[path]?() { return store }
            let store = try Store(url: url, allowsSave: allowsSave)
            openStores[path] = { [weak store] in store }
            return store
        }
    }

    private init(url: URL?, allowsSave: Bool) throws {
        self.url = url
        self.allowsSave = allowsSave
        guard let url else { return }
        let files = FileManager.default
        try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        fileLock = try FileLock(url.appendingPathExtension("lock"))
        if files.fileExists(atPath: url.path) {
            try load(from: url)
        } else {
            try Data().write(to: url)
        }
        file = try FileHandle(forWritingTo: url)
        try file?.seekToEnd()
    }

    deinit { try? file?.close() }

    private func load(from url: URL) throws {
        let data = try Data(contentsOf: url)
        var written = 0
        var start = data.startIndex
        while let end = data[start...].firstIndex(of: UInt8(ascii: "\n")) {
            if end > start {
                let transaction: StoreTransaction
                do { transaction = try JSONDecoder().decode(StoreTransaction.self, from: data[start..<end]) } catch {
                    throw SwiftDataError("\(url.path) is damaged at byte \(start) and was left as it is: \(error)")
                }
                written += transaction.put.count + transaction.delete.count
                apply(transaction)
            }
            start = data.index(after: end)
        }
        let live = records.values.reduce(0) { $0 + $1.count }
        if written > 1000, written > live * 3 {
            let everything = StoreTransaction(schema: _schemaVersion, put: records.values.flatMap(\.values))
            try line(everything).write(to: url, options: .atomic)
        } else if start < data.endIndex {
            // A save that a crash cut short.
            let file = try FileHandle(forWritingTo: url)
            try file.truncate(atOffset: UInt64(start - data.startIndex))
            try file.close()
        }
    }

    private func line(_ transaction: StoreTransaction) throws -> Data {
        try JSONEncoder().encode(transaction) + Data("\n".utf8)
    }

    private func apply(_ transaction: StoreTransaction) {
        if let version = transaction.schema { _schemaVersion = version }
        for key in transaction.delete { records[key.entity]?[key.key] = nil }
        for record in transaction.put {
            records[record.entity, default: [:]][record.key] = record
            nextOrder = max(nextOrder, record.order + 1)
        }
    }

    var schemaVersion: Schema.Version? { lock.withLock { _schemaVersion } }
    var isEmpty: Bool { lock.withLock { records.values.allSatisfy(\.isEmpty) } }

    func takeOrder() -> Int {
        lock.withLock {
            defer { nextOrder += 1 }
            return nextOrder
        }
    }

    func all(_ entity: String) -> [Record] { lock.withLock { records[entity].map { Array($0.values) } ?? [] } }
    func count(_ entity: String) -> Int { lock.withLock { records[entity]?.count ?? 0 } }
    func record(_ entity: String, _ key: String) -> Record? { lock.withLock { records[entity]?[key] } }

    /// Writes the transaction, then tells the other contexts. Nothing changes if writing fails.
    func commit(_ transaction: StoreTransaction, from source: ModelContext?) throws {
        let others: [ModelContext] = try lock.withLock {
            guard allowsSave else { throw SwiftDataError("This store does not allow saving.") }
            if let file {
                let start = try file.offset()
                do {
                    try file.write(contentsOf: line(transaction))
                    try file.synchronize()
                } catch {
                    try? file.truncate(atOffset: start)
                    throw error
                }
            }
            apply(transaction)
            contexts = contexts.filter { $0.value() != nil }
            return contexts.values.compactMap { $0() }.filter { $0 !== source }
        }
        let keys = transaction.put.map { StoreTransaction.Key(entity: $0.entity, key: $0.key) } + transaction.delete
        for context in others { context.noteExternalChanges(keys) }
    }

    func add(_ context: ModelContext) {
        lock.withLock { contexts[ObjectIdentifier(context)] = { [weak context] in context } }
    }
}

/// Keeps a second process from writing the same store.
private final class FileLock {
    #if os(Windows)
    private let handle: HANDLE

    init(_ url: URL) throws {
        let opened = url.path.withCString(encodedAs: UTF16.self) {
            CreateFileW($0, DWORD(GENERIC_WRITE), 0, nil, DWORD(OPEN_ALWAYS), DWORD(FILE_ATTRIBUTE_NORMAL), nil)
        }
        guard let opened, opened != INVALID_HANDLE_VALUE else {
            throw SwiftDataError("\(url.path) is in use by another process.")
        }
        handle = opened
    }

    deinit { CloseHandle(handle) }
    #else
    private let descriptor: Int32

    init(_ url: URL) throws {
        descriptor = open(url.path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { throw SwiftDataError("Cannot open \(url.path).") }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            close(descriptor)
            throw SwiftDataError("\(url.path) is in use by another process.")
        }
    }

    deinit { close(descriptor) }
    #endif
}
