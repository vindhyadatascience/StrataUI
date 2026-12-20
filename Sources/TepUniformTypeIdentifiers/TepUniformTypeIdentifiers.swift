import Foundation

/// Pure-Swift Uniform Type Identifier implementation compatible with Apple's `UniformTypeIdentifiers.UTType`.
/// Re-exported by `TepCore` (SwiftUI) and the non-Apple `UniformTypeIdentifiers` drop-in shim product
/// so model, export, and UI targets share one unified `UTType` without pulling UI types into model files.
public struct UTType: Equatable, Hashable, Sendable, Codable {
    public let identifier: String
    public let preferredFilenameExtension: String?
    public let preferredMIMEType: String?
    public let localizedDescription: String?
    private let supertypeIdentifiers: Set<String>

    nonisolated public init(
        identifier: String,
        preferredFilenameExtension: String? = nil,
        preferredMIMEType: String? = nil,
        localizedDescription: String? = nil,
        supertypes: Set<String> = []
    ) {
        self.identifier = identifier
        self.preferredFilenameExtension = preferredFilenameExtension
        self.preferredMIMEType = preferredMIMEType
        self.localizedDescription = localizedDescription ?? identifier
        self.supertypeIdentifiers = supertypes
    }

    nonisolated public init?(_ identifier: String) {
        guard !identifier.isEmpty else { return nil }
        if let known = Self.knownByIdentifier[identifier] {
            self = known
        } else {
            self.init(identifier: identifier, supertypes: ["public.data", "public.item"])
        }
    }

    nonisolated public init(filenameExtension: String) {
        let ext = filenameExtension.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        if let known = Self.knownByExtension[ext] {
            self = known
        } else {
            self.init(
                identifier: "dyn.ext.\(ext)",
                preferredFilenameExtension: ext.isEmpty ? nil : ext,
                supertypes: ["public.data", "public.item"]
            )
        }
    }

    nonisolated public init?(filenameExtension: String, conformingTo supertype: UTType) {
        let ext = filenameExtension.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        guard !ext.isEmpty else { return nil }
        if let known = Self.knownByExtension[ext], known.conforms(to: supertype) {
            self = known
        } else {
            self.init(
                identifier: "dyn.ext.\(ext)",
                preferredFilenameExtension: ext,
                supertypes: supertype.supertypeIdentifiers.union([supertype.identifier, "public.data", "public.item"])
            )
        }
    }

    nonisolated public init?(mimeType: String, conformingTo supertype: UTType = .data) {
        let normalized = mimeType.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return nil }
        if let known = Self.knownByMIME[normalized], known.conforms(to: supertype) {
            self = known
        } else {
            self.init(
                identifier: "dyn.mime.\(normalized)",
                preferredMIMEType: normalized,
                supertypes: supertype.supertypeIdentifiers.union([supertype.identifier, "public.data", "public.item"])
            )
        }
    }

    nonisolated public init(exportedAs identifier: String, conformingTo supertype: UTType? = nil) {
        var supers: Set<String> = ["public.data", "public.item"]
        if let supertype {
            supers.insert(supertype.identifier)
            supers.formUnion(supertype.supertypeIdentifiers)
        }
        self.init(identifier: identifier, supertypes: supers)
    }

    nonisolated public init(importedAs identifier: String, conformingTo supertype: UTType? = nil) {
        var supers: Set<String> = ["public.data", "public.item"]
        if let supertype {
            supers.insert(supertype.identifier)
            supers.formUnion(supertype.supertypeIdentifiers)
        }
        self.init(identifier: identifier, supertypes: supers)
    }

    nonisolated public func conforms(to type: UTType) -> Bool {
        if identifier == type.identifier { return true }
        return supertypeIdentifiers.contains(type.identifier)
    }

    nonisolated public func isSubtype(of type: UTType) -> Bool {
        identifier != type.identifier && conforms(to: type)
    }

    nonisolated public func isSupertype(of type: UTType) -> Bool {
        type.isSubtype(of: self)
    }

    public static func == (lhs: UTType, rhs: UTType) -> Bool {
        lhs.identifier == rhs.identifier
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(identifier)
    }

    // MARK: - Canonical System UTTypes

    public static let item = UTType(identifier: "public.item")
    public static let content = UTType(identifier: "public.content", supertypes: ["public.item"])
    public static let data = UTType(identifier: "public.data", supertypes: ["public.item"])
    public static let directory = UTType(identifier: "public.directory", supertypes: ["public.item"])
    public static let folder = UTType(identifier: "public.folder", supertypes: ["public.directory", "public.item"])
    public static let url = UTType(identifier: "public.url", supertypes: ["public.data", "public.item"])
    public static let fileURL = UTType(identifier: "public.file-url", supertypes: ["public.url", "public.data", "public.item"])

    public static let text = UTType(identifier: "public.text", preferredFilenameExtension: "txt", preferredMIMEType: "text/plain", supertypes: ["public.content", "public.data", "public.item"])
    public static let plainText = UTType(identifier: "public.plain-text", preferredFilenameExtension: "txt", preferredMIMEType: "text/plain", supertypes: ["public.text", "public.content", "public.data", "public.item"])
    public static let utf8PlainText = UTType(identifier: "public.utf8-plain-text", preferredFilenameExtension: "txt", preferredMIMEType: "text/plain", supertypes: ["public.plain-text", "public.text", "public.content", "public.data", "public.item"])
    public static let utf16PlainText = UTType(identifier: "public.utf16-plain-text", preferredFilenameExtension: "txt", preferredMIMEType: "text/plain", supertypes: ["public.plain-text", "public.text", "public.content", "public.data", "public.item"])
    public static let rtf = UTType(identifier: "public.rtf", preferredFilenameExtension: "rtf", preferredMIMEType: "application/rtf", supertypes: ["public.text", "public.content", "public.data", "public.item"])
    public static let html = UTType(identifier: "public.html", preferredFilenameExtension: "html", preferredMIMEType: "text/html", supertypes: ["public.text", "public.content", "public.data", "public.item"])
    public static let xml = UTType(identifier: "public.xml", preferredFilenameExtension: "xml", preferredMIMEType: "application/xml", supertypes: ["public.text", "public.content", "public.data", "public.item"])
    public static let json = UTType(identifier: "public.json", preferredFilenameExtension: "json", preferredMIMEType: "application/json", supertypes: ["public.text", "public.content", "public.data", "public.item"])
    public static let yaml = UTType(identifier: "public.yaml", preferredFilenameExtension: "yaml", preferredMIMEType: "application/yaml", supertypes: ["public.text", "public.content", "public.data", "public.item"])
    public static let commaSeparatedText = UTType(identifier: "public.comma-separated-values-text", preferredFilenameExtension: "csv", preferredMIMEType: "text/csv", supertypes: ["public.plain-text", "public.text", "public.content", "public.data", "public.item"])
    public static let tabSeparatedText = UTType(identifier: "public.tab-separated-values-text", preferredFilenameExtension: "tsv", preferredMIMEType: "text/tab-separated-values", supertypes: ["public.plain-text", "public.text", "public.content", "public.data", "public.item"])
    public static let sourceCode = UTType(identifier: "public.source-code", supertypes: ["public.plain-text", "public.text", "public.content", "public.data", "public.item"])
    public static let swiftSource = UTType(identifier: "public.swift-source", preferredFilenameExtension: "swift", supertypes: ["public.source-code", "public.plain-text", "public.text", "public.content", "public.data", "public.item"])
    public static let propertyList = UTType(identifier: "com.apple.property-list", preferredFilenameExtension: "plist", supertypes: ["public.data", "public.item"])

    public static let image = UTType(identifier: "public.image", supertypes: ["public.content", "public.data", "public.item"])
    public static let png = UTType(identifier: "public.png", preferredFilenameExtension: "png", preferredMIMEType: "image/png", supertypes: ["public.image", "public.content", "public.data", "public.item"])
    public static let jpeg = UTType(identifier: "public.jpeg", preferredFilenameExtension: "jpg", preferredMIMEType: "image/jpeg", supertypes: ["public.image", "public.content", "public.data", "public.item"])
    public static let gif = UTType(identifier: "com.compuserve.gif", preferredFilenameExtension: "gif", preferredMIMEType: "image/gif", supertypes: ["public.image", "public.content", "public.data", "public.item"])
    public static let heic = UTType(identifier: "public.heic", preferredFilenameExtension: "heic", preferredMIMEType: "image/heic", supertypes: ["public.image", "public.content", "public.data", "public.item"])
    public static let tiff = UTType(identifier: "public.tiff", preferredFilenameExtension: "tiff", preferredMIMEType: "image/tiff", supertypes: ["public.image", "public.content", "public.data", "public.item"])
    public static let bmp = UTType(identifier: "com.microsoft.bmp", preferredFilenameExtension: "bmp", preferredMIMEType: "image/bmp", supertypes: ["public.image", "public.content", "public.data", "public.item"])
    public static let svg = UTType(identifier: "public.svg-image", preferredFilenameExtension: "svg", preferredMIMEType: "image/svg+xml", supertypes: ["public.image", "public.xml", "public.content", "public.data", "public.item"])

    public static let pdf = UTType(identifier: "com.adobe.pdf", preferredFilenameExtension: "pdf", preferredMIMEType: "application/pdf", supertypes: ["public.content", "public.data", "public.item"])
    public static let spreadsheet = UTType(identifier: "public.spreadsheet", supertypes: ["public.content", "public.data", "public.item"])
    public static let audio = UTType(identifier: "public.audio", supertypes: ["public.content", "public.data", "public.item"])
    public static let movie = UTType(identifier: "public.movie", supertypes: ["public.content", "public.data", "public.item"])
    public static let mpeg4Movie = UTType(identifier: "public.mpeg-4", preferredFilenameExtension: "mp4", preferredMIMEType: "video/mp4", supertypes: ["public.movie", "public.content", "public.data", "public.item"])
    public static let zip = UTType(identifier: "public.zip-archive", preferredFilenameExtension: "zip", preferredMIMEType: "application/zip", supertypes: ["public.data", "public.item"])
    public static let gzip = UTType(identifier: "org.gnu.gnu-zip-archive", preferredFilenameExtension: "gz", preferredMIMEType: "application/gzip", supertypes: ["public.data", "public.item"])

    private static let allKnown: [UTType] = [
        .item, .content, .data, .directory, .folder, .url, .fileURL,
        .text, .plainText, .utf8PlainText, .utf16PlainText, .rtf, .html, .xml, .json, .yaml,
        .commaSeparatedText, .tabSeparatedText, .sourceCode, .swiftSource, .propertyList,
        .image, .png, .jpeg, .gif, .heic, .tiff, .bmp, .svg,
        .pdf, .spreadsheet, .audio, .movie, .mpeg4Movie, .zip, .gzip,
    ]

    private static let knownByIdentifier: [String: UTType] = {
        var map: [String: UTType] = [:]
        for t in allKnown { map[t.identifier] = t }
        return map
    }()

    private static let knownByExtension: [String: UTType] = {
        var map: [String: UTType] = [:]
        for t in allKnown {
            if let ext = t.preferredFilenameExtension, map[ext] == nil {
                map[ext] = t
            }
        }
        map["jpeg"] = .jpeg
        map["htm"] = .html
        map["yml"] = .yaml
        map["tif"] = .tiff
        map["txt"] = .plainText
        return map
    }()

    private static let knownByMIME: [String: UTType] = {
        var map: [String: UTType] = [:]
        for t in allKnown {
            if let mime = t.preferredMIMEType, map[mime] == nil {
                map[mime] = t
            }
        }
        return map
    }()
}
