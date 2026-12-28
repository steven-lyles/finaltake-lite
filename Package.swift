// swift-tools-version:5.9
import PackageDescription

// The image engine only. The Mac prototype app and command-line runner live in the engine's own repo.
let package = Package(
  name: "FinalTakeCore",
  platforms: [.macOS(.v14), .iOS(.v17)],
  products: [
    .library(name: "FinalTakeCore", targets: ["FinalTakeCore"]),
  ],
  targets: [
    .target(name: "FinalTakeCore", path: "FinalTakeCore"),
    .testTarget(name: "FinalTakeCoreTests", dependencies: ["FinalTakeCore"], path: "FinalTakeCoreTests"),
  ]
)
