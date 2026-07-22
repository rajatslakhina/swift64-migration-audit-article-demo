// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MigrationAuditKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MigrationAuditKit", targets: ["MigrationAuditKit"])
    ],
    targets: [
        .target(name: "MigrationAuditKit"),
        .testTarget(name: "MigrationAuditKitTests", dependencies: ["MigrationAuditKit"])
    ]
)
