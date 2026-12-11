// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Aracne",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Aracne", targets: ["AracneApp"]),
        .executable(name: "AracneWidget", targets: ["AracneWidget"]),
    ],
    targets: [
        // Pure simulation: model, behavior, locomotion/IK, web, insects, progression, persistence.
        .target(name: "SpiderCore", path: "Sources/SpiderCore"),
        // Procedural Core Graphics rendering of spider, insects and silk.
        .target(name: "SpiderRender", dependencies: ["SpiderCore"], path: "Sources/SpiderRender"),
        // macOS integration: overlay windows, menu bar, Nest, settings, audio, desktop sensing.
        .target(name: "AracneKit", dependencies: ["SpiderCore", "SpiderRender"], path: "Sources/AracneKit"),
        // Thin executable entry point.
        .executableTarget(name: "AracneApp", dependencies: ["AracneKit"], path: "Sources/AracneApp"),
        // WidgetKit extension (packaged as PlugIns/AracneWidget.appex); reads the status the app publishes.
        .executableTarget(name: "AracneWidget", path: "Sources/AracneWidget",
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-application_extension"])]),
        .testTarget(
            name: "SpiderCoreTests",
            dependencies: ["SpiderCore", "SpiderRender", "AracneKit"],
            path: "Tests/SpiderCoreTests"
        ),
    ],
    swiftLanguageModes: [.v5]
)
