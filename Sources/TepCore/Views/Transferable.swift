// CoreTransferable off Apple platforms: how an app's own types are read from what people pick.

import Foundation

#if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
public protocol TransferRepresentation<Item> {
    associatedtype Item
}

public protocol Transferable {
    associatedtype Representation: TransferRepresentation
    @TransferRepresentationBuilder<Self>
    static var transferRepresentation: Representation { get }
}

/// Something picked, dropped or pasted, for a representation to read.
struct _TransferSource: Sendable {
    var types: [UTType]
    var data: Data?
    var file: URL?

    func loadedData() throws -> Data? { try data ?? file.map { try Data(contentsOf: $0) } }

    /// The file, or a temporary one with the data.
    func loadedFile() throws -> (url: URL, isOriginal: Bool)? {
        if let file { return (file, true) }
        guard let data else { return nil }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let suffix = types.lazy.compactMap(\.preferredFilenameExtension).first
        let url = folder.appendingPathComponent("item" + (suffix.map { "." + $0 } ?? ""))
        try data.write(to: url)
        return (url, false)
    }

    /// Whether what this holds may be of `type`: a picker often knows only that it is an image.
    func mayBe(_ type: UTType) -> Bool {
        types.isEmpty || types.contains { $0.conforms(to: type) || type.conforms(to: $0) }
    }
}

/// A representation that TepUI knows how to read with. Nil if it can't read this.
protocol _ReadingRepresentation {
    func item(from source: _TransferSource) async throws -> Any?
}

/// A representation that TepUI knows how to write with.
protocol _WritingRepresentation {
    func parts(of item: Any) async throws -> [(type: UTType, data: Data)]
}

extension Transferable {
    static func _parts(of item: Self) async throws -> [(type: UTType, data: Data)] {
        try await (transferRepresentation as? any _WritingRepresentation)?.parts(of: item) ?? []
    }

    static func _item(from source: _TransferSource) async throws -> Self? {
        try await (transferRepresentation as? any _ReadingRepresentation)?.item(from: source) as? Self
    }
}

public struct SentTransferredFile: Equatable, Hashable, Sendable {
    public let file: URL
    public let allowAccessingOriginalFile: Bool

    nonisolated public init(_ file: URL, allowAccessingOriginalFile: Bool = false) {
        self.file = file
        self.allowAccessingOriginalFile = allowAccessingOriginalFile
    }
}

public struct ReceivedTransferredFile: Equatable, Hashable, Sendable {
    public let file: URL
    public let isOriginalFile: Bool

    nonisolated public init(_ file: URL, isOriginalFile: Bool = false) {
        self.file = file
        self.isOriginalFile = isOriginalFile
    }
}

public struct DataRepresentation<Item>: TransferRepresentation {
    public let contentType: UTType
    private let exporter: (@Sendable (Item) async throws -> Data)?
    private let importer: (@Sendable (Data) async throws -> Item)?

    nonisolated public init(
        contentType: UTType,
        exporting: @escaping @Sendable (Item) async throws -> Data,
        importing: @escaping @Sendable (Data) async throws -> Item
    ) {
        self.contentType = contentType
        self.exporter = exporting
        self.importer = importing
    }

    nonisolated public init(
        exportedContentType contentType: UTType,
        exporting: @escaping @Sendable (Item) async throws -> Data
    ) {
        self.contentType = contentType
        self.exporter = exporting
        self.importer = nil
    }

    nonisolated public init(
        importedContentType contentType: UTType,
        importing: @escaping @Sendable (Data) async throws -> Item
    ) {
        self.contentType = contentType
        self.exporter = nil
        self.importer = importing
    }

    public func exportedData(for item: Item) async throws -> Data? {
        try await exporter?(item)
    }

    public func importedItem(from data: Data) async throws -> Item? {
        try await importer?(data)
    }
}

extension DataRepresentation: _WritingRepresentation {
    func parts(of item: Any) async throws -> [(type: UTType, data: Data)] {
        guard let exporter, let item = item as? Item else { return [] }
        return [(contentType, try await exporter(item))]
    }
}

extension DataRepresentation: _ReadingRepresentation {
    func item(from source: _TransferSource) async throws -> Any? {
        guard let importer, source.mayBe(contentType), let data = try source.loadedData() else { return nil }
        return try await importer(data)
    }
}

public struct CodableRepresentation<Item: Codable, Encoder, Decoder>: TransferRepresentation {
    public let contentType: UTType
    private let decode: @Sendable (Data) throws -> Item?
    private let encode: @Sendable (Item) throws -> Data?

    nonisolated public init(for itemType: Item.Type = Item.self, contentType: UTType) where Encoder == JSONEncoder, Decoder == JSONDecoder {
        _ = itemType
        self.contentType = contentType
        decode = { try JSONDecoder().decode(Item.self, from: $0) }
        encode = { try JSONEncoder().encode($0) }
    }

    nonisolated public init(
        for itemType: Item.Type = Item.self,
        contentType: UTType,
        encoder: Encoder,
        decoder: Decoder
    ) {
        _ = itemType
        self.contentType = contentType
        nonisolated(unsafe) let decoder = decoder, encoder = encoder
        encode = {
            if let encoder = encoder as? JSONEncoder { return try encoder.encode($0) }
            if let encoder = encoder as? PropertyListEncoder { return try encoder.encode($0) }
            return nil
        }
        decode = {
            if let decoder = decoder as? JSONDecoder { return try decoder.decode(Item.self, from: $0) }
            if let decoder = decoder as? PropertyListDecoder { return try decoder.decode(Item.self, from: $0) }
            return nil
        }
    }
}

extension CodableRepresentation: _WritingRepresentation {
    func parts(of item: Any) async throws -> [(type: UTType, data: Data)] {
        guard let item = item as? Item, let data = try encode(item) else { return [] }
        return [(contentType, data)]
    }
}

extension CodableRepresentation: _ReadingRepresentation {
    func item(from source: _TransferSource) async throws -> Any? {
        guard source.mayBe(contentType), let data = try source.loadedData() else { return nil }
        return try decode(data)
    }
}

public struct FileRepresentation<Item>: TransferRepresentation {
    public let contentType: UTType
    private let importer: (@Sendable (ReceivedTransferredFile) async throws -> Item)?
    private let exporter: (@Sendable (Item) async throws -> SentTransferredFile)?

    nonisolated public init(
        contentType: UTType,
        shouldAttemptToOpenInPlace: Bool = false,
        exporting: @escaping @Sendable (Item) async throws -> SentTransferredFile,
        importing: @escaping @Sendable (ReceivedTransferredFile) async throws -> Item
    ) {
        _ = shouldAttemptToOpenInPlace
        self.contentType = contentType
        exporter = exporting
        importer = importing
    }

    nonisolated public init(
        exportedContentType contentType: UTType,
        shouldAllowToOpenInPlace: Bool = false,
        exporting: @escaping @Sendable (Item) async throws -> SentTransferredFile
    ) {
        _ = shouldAllowToOpenInPlace
        self.contentType = contentType
        exporter = exporting
        importer = nil
    }

    nonisolated public init(
        importedContentType contentType: UTType,
        shouldAttemptToOpenInPlace: Bool = false,
        importing: @escaping @Sendable (ReceivedTransferredFile) async throws -> Item
    ) {
        _ = shouldAttemptToOpenInPlace
        self.contentType = contentType
        exporter = nil
        importer = importing
    }
}

extension FileRepresentation: _WritingRepresentation {
    func parts(of item: Any) async throws -> [(type: UTType, data: Data)] {
        guard let exporter, let item = item as? Item else { return [] }
        return [(contentType, try Data(contentsOf: try await exporter(item).file))]
    }
}

extension FileRepresentation: _ReadingRepresentation {
    func item(from source: _TransferSource) async throws -> Any? {
        guard let importer, source.mayBe(contentType), let file = try source.loadedFile() else { return nil }
        return try await importer(ReceivedTransferredFile(file.url, isOriginalFile: file.isOriginal))
    }
}

public struct ProxyRepresentation<Item, Proxy: Transferable>: TransferRepresentation {
    private let importer: (@Sendable (Proxy) async throws -> Item)?
    private let exporter: (@Sendable (Item) async throws -> Proxy)?

    nonisolated public init(
        exporting: @escaping @Sendable (Item) async throws -> Proxy,
        importing: @escaping @Sendable (Proxy) async throws -> Item
    ) {
        exporter = exporting
        importer = importing
    }

    nonisolated public init(exporting: @escaping @Sendable (Item) async throws -> Proxy) {
        exporter = exporting
        importer = nil
    }

    nonisolated public init(importing: @escaping @Sendable (Proxy) async throws -> Item) {
        exporter = nil
        importer = importing
    }
}

extension ProxyRepresentation: _WritingRepresentation {
    func parts(of item: Any) async throws -> [(type: UTType, data: Data)] {
        guard let exporter, let item = item as? Item else { return [] }
        return try await Proxy._parts(of: try await exporter(item))
    }
}

extension ProxyRepresentation: _ReadingRepresentation {
    func item(from source: _TransferSource) async throws -> Any? {
        guard let importer, let proxy = try await Proxy._item(from: source) else { return nil }
        return try await importer(proxy)
    }
}

public struct _CombinedTransferRepresentation<First: TransferRepresentation, Second: TransferRepresentation>: TransferRepresentation where First.Item == Second.Item {
    public typealias Item = First.Item
    public let first: First
    public let second: Second

    nonisolated public init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }
}

extension _CombinedTransferRepresentation: _WritingRepresentation {
    func parts(of item: Any) async throws -> [(type: UTType, data: Data)] {
        nonisolated(unsafe) let item = item
        let others = try await (second as? any _WritingRepresentation)?.parts(of: item) ?? []
        return try await ((first as? any _WritingRepresentation)?.parts(of: item) ?? []) + others
    }
}

extension _CombinedTransferRepresentation: _ReadingRepresentation {
    func item(from source: _TransferSource) async throws -> Any? {
        if let item = try await (first as? any _ReadingRepresentation)?.item(from: source) { return item }
        return try await (second as? any _ReadingRepresentation)?.item(from: source)
    }
}

public struct _SuggestedFileNameTransferRepresentation<Base: TransferRepresentation>: TransferRepresentation {
    public typealias Item = Base.Item
    public let base: Base
    private let fileNameProvider: @Sendable (Item) -> String?

    nonisolated public init(base: Base, fileName: @escaping @Sendable (Item) -> String?) {
        self.base = base
        self.fileNameProvider = fileName
    }

    nonisolated public func suggestedFileName(for item: Item) -> String? {
        fileNameProvider(item)
    }
}

extension _SuggestedFileNameTransferRepresentation: _WritingRepresentation {
    func parts(of item: Any) async throws -> [(type: UTType, data: Data)] {
        try await (base as? any _WritingRepresentation)?.parts(of: item) ?? []
    }
}

extension _SuggestedFileNameTransferRepresentation: _ReadingRepresentation {
    func item(from source: _TransferSource) async throws -> Any? {
        try await (base as? any _ReadingRepresentation)?.item(from: source)
    }
}

public extension TransferRepresentation {
    nonisolated func suggestedFileName(_ fileName: String?) -> _SuggestedFileNameTransferRepresentation<Self> {
        _SuggestedFileNameTransferRepresentation(base: self) { _ in fileName }
    }

    nonisolated func suggestedFileName(
        _ fileName: @escaping @Sendable (Item) -> String?
    ) -> _SuggestedFileNameTransferRepresentation<Self> {
        _SuggestedFileNameTransferRepresentation(base: self, fileName: fileName)
    }
}

@resultBuilder
public struct TransferRepresentationBuilder<Item> {
    nonisolated public static func buildExpression<R: TransferRepresentation>(
        _ expression: R
    ) -> R where R.Item == Item {
        expression
    }

    nonisolated public static func buildPartialBlock<R: TransferRepresentation>(
        first: R
    ) -> R where R.Item == Item {
        first
    }

    nonisolated public static func buildPartialBlock<R0: TransferRepresentation, R1: TransferRepresentation>(
        accumulated: R0,
        next: R1
    ) -> _CombinedTransferRepresentation<R0, R1> where R0.Item == Item, R1.Item == Item {
        _CombinedTransferRepresentation(accumulated, next)
    }
}

extension Data: Transferable {
    public static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(contentType: .data) { $0 } importing: { $0 }
    }
}

/// Can be received, not sent, as an `Image` may be a symbol or a name.
extension Image: Transferable {
    public static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { Image(data: $0) }
    }
}

extension String: Transferable {
    public static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(contentType: .utf8PlainText) { Data($0.utf8) } importing: {
            String(decoding: $0, as: UTF8.self)
        }
    }
}

extension URL: Transferable {
    public static var transferRepresentation: DataRepresentation<URL> {
        DataRepresentation(contentType: .url) { Data($0.absoluteString.utf8) } importing: {
            URL(string: String(decoding: $0, as: UTF8.self)) ?? URL(fileURLWithPath: "/")
        }
    }
}
#endif
