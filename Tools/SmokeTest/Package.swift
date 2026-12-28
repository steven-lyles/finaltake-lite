// swift-tools-version:5.9
import PackageDescription

// A command-line tool that runs the engine on folders of photos and saves what it produced, so a
// change to the engine can be checked for unintended differences. It is not part of the app.
let package = Package(
  name: "FinalTakeSmokeTest",
  platforms: [.macOS(.v14)],
  products: [
    .executable(name: "finaltake-smoke", targets: ["FinalTakeSmoke"]),
  ],
  dependencies: [
    // The repository root, which holds the FinalTakeCore package. Its identity is the folder name.
    .package(path: "../.."),
  ],
  targets: [
    .executableTarget(
      name: "FinalTakeSmoke",
      dependencies: [.product(name: "FinalTakeCore", package: "finaltake-lite")],
      path: "Sources"
    ),
  ]
)
