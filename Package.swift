// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MacUtils",
    platforms: [.macOS(.v26)],
    targets: [
        // Capa en C que habla con el chip de sensores (AppleSMC) vía IOKit.
        .target(
            name: "CSMC",
            linkerSettings: [.linkedFramework("IOKit")]
        ),
        // La app de la barra de menú (SwiftUI).
        .executableTarget(
            name: "MacUtils",
            dependencies: ["CSMC"],
            linkerSettings: [.linkedFramework("ServiceManagement")]
        ),
        .testTarget(
            name: "MacUtilsTests",
            dependencies: ["MacUtils"]
        ),
    ]
)
