// swift-tools-version: 6.2
// An existing app that adopts TepUI through its drop-in products must still build on a Mac against
// the real frameworks (strata-81t.1).
import PackageDescription
let other: TargetDependencyCondition? = .when(platforms: [.linux, .windows, .android])
let package = Package(name: "OptionAFixture", defaultLocalization: "en", platforms: [.macOS(.v14)],
  dependencies: [.package(name: "TepUI", path: "../..")],
  targets: [.target(name: "Shared", dependencies: ["SwiftUI","Combine","Charts","UniformTypeIdentifiers","OSLog","os","CoreGraphics","CoreTransferable","Accessibility","StoreKit","AVKit","PhotosUI","SwiftData"].map { .product(name: $0, package: "TepUI", condition: other) },
    resources: [.process("Assets.xcassets"), .process("Localizable.xcstrings")],
    // As docs/GettingStarted.md says, for files that import only Foundation.
    swiftSettings: [.unsafeFlags(["Observation", "FoundationNetworking", "Combine", "SwiftUI"].flatMap { ["-Xfrontend", "-import-module", "-Xfrontend", $0] }, .when(platforms: [.linux, .windows, .android]))],
    plugins: [.plugin(name: "TepResourceSymbols", package: "TepUI")])])
