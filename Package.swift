// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MyMacCare",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "MyMacCare", targets: ["MyMacCare"])
    ],
    targets: [
        .executableTarget(
            name: "MyMacCare",
            path: "Sources/MyMacCare",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("IOKit"),
                .linkedFramework("CryptoKit"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("UserNotifications")
            ]
        )
    ]
)
