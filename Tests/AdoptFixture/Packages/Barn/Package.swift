// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Barn",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [.library(name: "Barn", targets: ["Barn"])],
    dependencies: [.package(path: "../Weather")],
    targets: [
        .target(name: "Barn", dependencies: [.target(name: "Stock"), .product(name: "Weather", package: "Weather")]),
        .target(name: "Stock", path: "Stock"),
        .testTarget(name: "BarnTests", dependencies: ["Barn"]),
    ]
)
