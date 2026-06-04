// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BookrotKit",
    platforms: [
        .iOS("17.4"),
        .macOS(.v13)
    ],
    products: [
        .library(name: "BookrotKit", targets: ["BookrotKit"])
    ],
    targets: [
        .target(name: "BookrotKit"),
        // Dev-time content pipeline (M4). Mac-only; never linked into the app.
        // Converts source texts (Project Gutenberg + BSB Bible) into the reader's
        // Book JSON. Run with: swift run bookrot-ingest <catalog> <cacheDir> <outFile>
        .executableTarget(name: "bookrot-ingest", dependencies: ["BookrotKit"]),
        .testTarget(name: "BookrotKitTests", dependencies: ["BookrotKit"])
    ]
)
