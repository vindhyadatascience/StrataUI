// Compiler plugin for `#Preview` and `@Previewable` outside Apple platforms (strata-7f4.16).
//
// Previews only run in Xcode, so both macros expand to nothing. The compiler still type-checks a
// `#Preview` body against the macro's declaration before it asks the plugin, so mistakes are
// reported as they are with SwiftUI. Because the expansion never depends on the source, this
// plugin answers the compiler's plugin protocol directly instead of using swift-syntax, which
// would add minutes to clean release builds: messages are JSON, each preceded by its byte count
// as a little-endian UInt64, on stdin/stdout (see swift-syntax's
// SwiftCompilerPluginMessageHandling/PluginMessages.swift).

#if os(Windows)
import ucrt
#elseif canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(Android)
import Android
#endif

#if os(Windows)
// ucrt's stdin/stdout are C macros, which Swift cannot import.
private let input = __acrt_iob_func(0)
private let output = __acrt_iob_func(1)
#else
// Avoid referencing mutable C globals `stdin`/`stdout` (rejected under Swift 6 on Linux glibc).
private let input = fdopen(0, "rb")!
private let output = fdopen(1, "wb")!
#endif

/// The newest protocol version this plugin speaks; version 5 added `expandMacroResult`.
private let pluginProtocolVersion = 8

@MainActor private func readExactly(_ count: Int) -> [UInt8]? {
    var buffer = [UInt8](repeating: 0, count: count)
    var offset = 0
    while offset < count {
        let n = buffer.withUnsafeMutableBytes { raw in
            fread(raw.baseAddress! + offset, 1, count - offset, input)
        }
        if n == 0 { return nil }
        offset += n
    }
    return buffer
}

@MainActor private func send(_ json: String) {
    var payload = Array(json.utf8)
    var header = UInt64(payload.count).littleEndian
    withUnsafeBytes(of: &header) { _ = fwrite($0.baseAddress, 1, 8, output) }
    payload.withUnsafeMutableBytes { _ = fwrite($0.baseAddress, 1, $0.count, output) }
    fflush(output)
}

/// The integer after `"protocolVersion":` in the host's capability message, if any.
private func hostProtocolVersion(in message: String) -> Int {
    guard let range = message.firstRange(of: "\"protocolVersion\":") else { return 0 }
    let digits = message[range.upperBound...].drop(while: { $0 == " " }).prefix(while: \.isNumber)
    return Int(digits) ?? 0
}

#if os(Windows)
// Binary I/O: no CRLF translation, and 0x1A is not end of file.
_ = _setmode(_fileno(input), 0x8000 /* _O_BINARY */)
_ = _setmode(_fileno(output), 0x8000)
#endif

var hostVersion = 0
while let header = readExactly(8) {
    let size = header.withUnsafeBytes { Int(UInt64(littleEndian: $0.loadUnaligned(as: UInt64.self))) }
    guard let body = readExactly(size) else { break }
    let message = String(decoding: body, as: UTF8.self)

    // A Codable enum is encoded as {"<case>": {…}}, so the case is the first key.
    if message.hasPrefix("{\"getCapability\"") {
        hostVersion = hostProtocolVersion(in: message)
        send("{\"getCapabilityResult\":{\"capability\":{\"protocolVersion\":\(pluginProtocolVersion)}}}")
    } else if message.hasPrefix("{\"expandFreestandingMacro\"") {
        send(hostVersion >= 5
            ? "{\"expandMacroResult\":{\"expandedSource\":\"\",\"diagnostics\":[]}}"
            : "{\"expandFreestandingMacroResult\":{\"expandedSource\":\"\",\"diagnostics\":[]}}")
    } else if message.hasPrefix("{\"expandAttachedMacro\"") {
        send(hostVersion >= 5
            ? "{\"expandMacroResult\":{\"expandedSource\":\"\",\"diagnostics\":[]}}"
            : "{\"expandAttachedMacroResult\":{\"expandedSources\":[],\"diagnostics\":[]}}")
    } else if message.hasPrefix("{\"loadPluginLibrary\"") {
        send("{\"loadPluginLibraryResult\":{\"loaded\":false,\"diagnostics\":[]}}")
    } else {
        break
    }
}
