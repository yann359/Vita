// swift-tools-version: 5.10
import PackageDescription
let package = Package(name: "VitaCore", platforms: [.macOS(.v14)],
  targets: [.target(name: "VitaCore", path: "Vita/Core"),
            .testTarget(name: "VitaCoreTests", dependencies: ["VitaCore"], path: "Tests")])
