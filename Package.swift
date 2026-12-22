// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "SoftLink",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "SoftLink", targets: ["SoftLink"])
    ],
    targets: [
        .target(name: "SoftLink", path: "Sources/SoftLink")
    ]
)