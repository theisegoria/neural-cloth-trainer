// swift-tools-version: 6.2

import PackageDescription

let standaloneSwiftSettings: [SwiftSetting] = [
    .swiftLanguageMode(.v6),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
]

let package = Package(
    name: "NeuralClothTrainer",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "ClothTrainerStandalone", targets: ["ClothTrainerStandalone"]),
        .library(name: "ClothTrainerKit", targets: ["ClothTrainerKit"]),
    ],
    targets: [
        .target(
            name: "EvoToolsCommon",
            path: "StandaloneSupport/EvoToolsCommon",
            swiftSettings: standaloneSwiftSettings
        ),
        .target(
            name: "EvoToolsIntentKit",
            dependencies: ["EvoToolsCommon"],
            path: "StandaloneSupport/EvoToolsIntentKit",
            swiftSettings: standaloneSwiftSettings
        ),
        .target(
            name: "ClothTrainerKit",
            dependencies: ["EvoToolsCommon", "EvoToolsIntentKit"],
            path: "Sources/ClothTrainerKit",
            swiftSettings: standaloneSwiftSettings
        ),
        .executableTarget(
            name: "ClothTrainerStandalone",
            dependencies: ["ClothTrainerKit", "EvoToolsCommon"],
            path: "Standalone/Sources/ClothTrainerStandalone",
            swiftSettings: standaloneSwiftSettings
        ),
        .testTarget(
            name: "ClothTrainerKitTests",
            dependencies: ["ClothTrainerKit", "EvoToolsCommon"],
            path: "Tests/ClothTrainerKitTests",
            swiftSettings: standaloneSwiftSettings
        ),
    ]
)
