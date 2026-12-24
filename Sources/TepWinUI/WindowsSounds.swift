import Foundation
import TepCore
#if os(Windows)
import WinSDK
#endif

/// Plays short sounds. Windows plays one of them at a time: a new one takes the place of the last, as its own do.
enum WindowsSounds {
    /// The sounds of Windows that come nearest to those of the Mac. They are named by file because the sounds that a
    /// person can choose for events ("SystemAsterisk") are almost all the same one from Windows 11 on.
    static let files = [
        "Basso": "Windows Critical Stop", "Blow": "Windows Balloon", "Bottle": "Windows Default", "Frog": "Windows Error",
        "Funk": "Windows Exclamation", "Glass": "Windows Ding", "Hero": "tada", "Morse": "Windows Navigation Start",
        "Ping": "ding", "Pop": "Windows Pop-up Blocked", "Purr": "Windows Notify System Generic", "Sosumi": "chord",
        "Submarine": "Windows Background", "Tink": "Windows Information Bar",
    ]

    private static let folder: String = {
        #if os(Windows)
        var path = [WCHAR](repeating: 0, count: Int(MAX_PATH) + 1)
        _ = GetSystemWindowsDirectoryW(&path, UINT(path.count))
        return String(decoding: path.prefix { $0 != 0 }, as: UTF16.self) + "/Media"
        #else
        return ""
        #endif
    }()

    /// The file to play, or nil: Windows plays only WAV here.
    static func path(for sound: TepSound) -> String? {
        switch sound {
        case .file(let url): return url.pathExtension.lowercased() == "wav" ? url.path : nil
        case .system(let name):
            return files[name].map { "\(folder)/\($0).wav" }
        }
    }

    #if os(Windows)
    /// Reading the file and waking the device can take a moment, which the window must not wait for.
    private static let queue = DispatchQueue(label: "Sounds", qos: .userInitiated)

    static func play(_ sound: TepSound) -> Bool {
        guard let path = path(for: sound), FileManager.default.fileExists(atPath: path) else { return false }
        let native = path.replacingOccurrences(of: "/", with: "\\")
        queue.async { _ = native.withCString(encodedAs: UTF16.self) { PlaySoundW($0, nil, DWORD(SND_ASYNC | SND_NODEFAULT | SND_FILENAME)) } }
        return true
    }

    static func stop() {
        queue.async { _ = PlaySoundW(nil, nil, 0) }
    }
    #endif
}
