import Foundation
import PackagePlugin

/// Generates `Color.searchBox`, `Image(.truck)` and `String(localized: .welcomeTitle)` from a target's
/// catalogs, as Xcode does. The result is empty on Apple platforms.
@main
struct TepResourceSymbols: BuildToolPlugin {
    func createBuildCommands(context: PluginContext, target: Target) throws -> [Command] {
        guard let target = target as? SourceModuleTarget else { return [] }
        var catalogs: [URL: Bool] = [:] // and whether each is a resource
        for file in target.sourceFiles {
            // Files in an asset catalog can be listed one by one.
            var url = file.url
            while url.pathComponents.count > 1, !["xcassets", "xcstrings"].contains(url.pathExtension) { url.deleteLastPathComponent() }
            if url.pathComponents.count > 1 { catalogs[url] = catalogs[url] == true || file.type == .resource }
        }
        guard !catalogs.isEmpty else { return [] }
        let output = context.pluginWorkDirectoryURL.appending(path: "ResourceSymbols.swift")
        // SwiftPM makes `Bundle.module` only for a target with resources.
        let bundle = catalogs.values.contains(true) ? ["--bundle", "Bundle.module"] : []
        let paths = catalogs.keys.sorted { $0.path < $1.path }
        return [.buildCommand(
            displayName: "Generating symbols for \(target.name)'s catalogs", executable: try context.tool(named: "TepCLI").url,
            arguments: ["symbols"] + paths.map { $0.path(percentEncoded: false) } + ["--out", output.path(percentEncoded: false)] + bundle,
            inputFiles: paths.flatMap(files(in:)), outputFiles: [output])]
    }

    private func files(in catalog: URL) -> [URL] {
        let inside = FileManager.default.enumerator(at: catalog, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        return inside.isEmpty ? [catalog] : inside.filter { !$0.hasDirectoryPath }
    }
}
