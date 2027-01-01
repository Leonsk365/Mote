// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Mote",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Mote", targets: ["Mote"]),
        .executable(name: "mote-probe", targets: ["MoteProbe"])
    ],
    targets: [
        .target(
            name: "MoteCore",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "Mote",
            dependencies: ["MoteCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "MoteProbe",
            dependencies: ["MoteCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "MoteCoreTests",
            dependencies: ["MoteCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
