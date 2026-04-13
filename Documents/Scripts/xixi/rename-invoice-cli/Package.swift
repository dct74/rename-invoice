// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "RenameInvoiceCLI",
    platforms: [.macOS(.v10_15)],
    products: [
        .executable(
            name: "rename-invoice",
            targets: ["RenameInvoice"]
        ),
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "RenameInvoice",
            path: ".",
            sources: ["main.swift"]
        )
    ]
)
