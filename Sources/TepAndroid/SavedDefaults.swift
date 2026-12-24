import Foundation
import TepCore
#if os(Android)
import Android
#endif

/// Keeps `UserDefaults` in files of the app's own. Foundation for Android looks for them in
/// `/Apple/Library/Preferences`, at the root of the device, where no app can write.
@MainActor
final class SavedDefaults {
    static let shared = SavedDefaults(
        directory: URL(fileURLWithPath: ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"] ?? NSHomeDirectory())
            .appendingPathComponent("defaults", isDirectory: true),
        keys: SavedDefaults.storedKeys
    )

    private let directory: URL
    /// The keys that were set, without those that only have a registered default.
    private let keys: @MainActor (UserDefaults, _ suite: String?) -> [String]
    private var loaded: Set<String?> = []
    private var written: [String?: Data] = [:]

    init(directory: URL, keys: @escaping @MainActor (UserDefaults, _ suite: String?) -> [String]) {
        self.directory = directory
        self.keys = keys
    }

    func install() {
        TepDefaultsPersistence.load = { [self] in if let suite = known($0) { load($0, suite: suite) } }
        TepDefaultsPersistence.save = { [self] in if let suite = known($0) { save($0, suite: suite) } }
        TepDefaultsPersistence.saveAll = { [self] in
            save(.standard, suite: nil)
            for name in SavedDefaults.suitesInUse() {
                if let defaults = UserDefaults(suiteName: name) { save(defaults, suite: name) }
            }
        }
        load(.standard, suite: nil)
        // An app may read these without `@AppStorage`.
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "plist" && file.lastPathComponent.hasPrefix("suite-") {
            let name = file.deletingPathExtension().lastPathComponent.dropFirst("suite-".count).removingPercentEncoding
            if let name, let defaults = UserDefaults(suiteName: name) { load(defaults, suite: name) }
        }
    }

    private func known(_ defaults: UserDefaults) -> String?? {
        switch TepDefaultsPersistence.suite(of: defaults) {
        case .standard: .some(nil)
        case .named(let name): .some(name)
        case .unknown: nil
        }
    }

    private func file(for suite: String?) -> URL {
        let name = suite.map { "suite-" + ($0.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? $0) } ?? "standard"
        return directory.appendingPathComponent("\(name).plist")
    }

    func load(_ defaults: UserDefaults, suite: String?) {
        guard loaded.insert(suite).inserted, let data = try? Data(contentsOf: file(for: suite)),
              let values = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else { return }
        written[suite] = data
        for (key, value) in values { defaults.set(value, forKey: key) }
    }

    func save(_ defaults: UserDefaults, suite: String?) {
        // What is there must not be replaced by what was set before it was read.
        load(defaults, suite: suite)
        var values: [String: Any] = [:]
        for key in keys(defaults, suite) { values[key] = defaults.object(forKey: key) }
        guard let data = try? PropertyListSerialization.data(fromPropertyList: values, format: .xml, options: 0),
              data != written[suite] else { return }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: file(for: suite), options: .atomic)
            written[suite] = data
        } catch {
            print("TepUI: could not save UserDefaults: \(error)")
        }
    }

    /// The suites that this process has read or written, also through a `UserDefaults` that TepUI never saw.
    private static func suitesInUse() -> [String] {
        #if os(Android)
        typealias CopyApplicationList = @convention(c) (UnsafeRawPointer?, UnsafeRawPointer?) -> UnsafeMutableRawPointer?
        let foundation = dlopen("libFoundation.so", RTLD_NOW)
        func constant(_ name: String) -> UnsafeRawPointer? {
            dlsym(foundation, name)?.assumingMemoryBound(to: UnsafeRawPointer?.self).pointee
        }
        guard let function = dlsym(foundation, "CFPreferencesCopyApplicationList"),
              let list = unsafeBitCast(function, to: CopyApplicationList.self)(
                constant("kCFPreferencesCurrentUser"), constant("kCFPreferencesAnyHost")) else { return [] }
        let names = Unmanaged<NSArray>.fromOpaque(list).takeRetainedValue()
        // The standard defaults are listed too, under the name of the process.
        let own = [ProcessInfo.processInfo.processName, Bundle.main.bundleIdentifier]
        return (0..<names.count).compactMap { names.object(at: $0) as? String }.filter { !own.contains($0) }
        #else
        return []
        #endif
    }

    private static func storedKeys(_ defaults: UserDefaults, suite: String?) -> [String] {
        #if os(Android)
        // Foundation has these functions but doesn't declare them. Its arrays and strings are
        // CoreFoundation's.
        typealias CopyKeyList = @convention(c) (UnsafeRawPointer?, UnsafeRawPointer?, UnsafeRawPointer?) -> UnsafeMutableRawPointer?
        let foundation = dlopen("libFoundation.so", RTLD_NOW)
        func constant(_ name: String) -> UnsafeRawPointer? {
            dlsym(foundation, name)?.assumingMemoryBound(to: UnsafeRawPointer?.self).pointee
        }
        if let function = dlsym(foundation, "CFPreferencesCopyKeyList") {
            let name = suite.map { NSString(string: $0) }
            let app = name.map { UnsafeRawPointer(Unmanaged.passUnretained($0).toOpaque()) } ?? constant("kCFPreferencesCurrentApplication")
            let list = withExtendedLifetime(name) {
                unsafeBitCast(function, to: CopyKeyList.self)(app, constant("kCFPreferencesCurrentUser"), constant("kCFPreferencesAnyHost"))
            }
            guard let list else { return [] }
            let keys = Unmanaged<NSArray>.fromOpaque(list).takeRetainedValue()
            return (0..<keys.count).compactMap { keys.object(at: $0) as? String }
        }
        #endif
        return Array(defaults.dictionaryRepresentation().keys)
    }
}
