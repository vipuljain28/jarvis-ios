// swift-tools-version: 6.0
import PackageDescription

// Keep the default core/test workflow dependency-free. Enable the native local
// ASR runtime explicitly after reviewing the SDK/build-route compatibility.
let enableWhisperKit = Context.environment["JARVIS_ENABLE_WHISPERKIT"] == "1"
let externalDependencies: [Package.Dependency] = enableWhisperKit
    ? [.package(url: "https://github.com/argmaxinc/argmax-oss-swift.git", exact: "1.1.0")]
    : []
let appDependencies: [Target.Dependency] = ["JarvisCore"] + (enableWhisperKit
    ? [.product(name: "WhisperKit", package: "argmax-oss-swift")]
    : [])

let package = Package(
    name: "JarvisCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v13)
    ],
    products: [
        .library(name: "JarvisCore", targets: ["JarvisCore"]),
        // xtool bundles this SwiftPM library product as the iOS application.
        .library(name: "JarvisApp", targets: ["JarvisApp"])
    ],
    dependencies: externalDependencies,
    targets: [
        .systemLibrary(
            name: "CSQLite",
            providers: [.apt(["libsqlite3-dev"]), .brew(["sqlite3"])]
        ),
        .target(name: "JarvisCore", dependencies: ["CSQLite"]),
        .target(
            name: "JarvisApp",
            dependencies: appDependencies,
            path: "JarvisApp",
            exclude: ["Agent/README.md", "Info.plist"]
        ),
        .testTarget(name: "JarvisCoreTests", dependencies: ["JarvisCore"])
    ]
)
