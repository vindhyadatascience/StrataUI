#if os(Windows)
import WinSDK

/// The text on the system's clipboard, whichever program copied it.
enum WindowsClipboard {
    static func text() -> String? {
        guard IsClipboardFormatAvailable(UINT(CF_UNICODETEXT)) else { return nil }
        // Another program may have it open for a moment.
        var attempts = 0
        while !OpenClipboard(nil) {
            attempts += 1
            if attempts == 10 { return nil }
            Sleep(10)
        }
        defer { CloseClipboard() }
        guard let memory = GetClipboardData(UINT(CF_UNICODETEXT)), let start = GlobalLock(memory) else { return nil }
        defer { GlobalUnlock(memory) }
        let units = UnsafeBufferPointer(start: start.assumingMemoryBound(to: UInt16.self), count: Int(GlobalSize(memory)) / 2)
        return String(decoding: units.prefix { $0 != 0 }, as: UTF16.self)
    }
}
#endif
