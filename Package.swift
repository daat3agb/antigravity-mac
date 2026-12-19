// swift-tools-version: 5.7
import PackageDescription

let package = Package(
    name: "AntigravityMac",
    platforms: [
        .macOS(.v12)
    ],
    products: [
        .executable(name: "AntigravityMac", targets: ["AntigravityMac"])
    ],
    targets: [
        .executableTarget(
            name: "AntigravityMac",
            path: "Sources/AntigravityMac",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("WebKit"),
                .linkedFramework("UniformTypeIdentifiers"),
                .linkedFramework("UserNotifications"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("Speech")
            ]
        )
    ]
)
