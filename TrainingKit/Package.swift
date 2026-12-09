// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TrainingKit",
    defaultLocalization: "en",
    platforms: [.iOS("26.0"), .macOS(.v14)],
    products: [
        .library(
            name: "TrainingKit",
            targets: [
                "TrainingDomain", "TrainingApplication", "TrainingRepositories", "TrainingAdapters",
                "TrainingInterface", "TrainingPresentation",
            ])
    ],
    targets: [
        .target(name: "TrainingDomain"),
        .target(name: "TrainingApplication", dependencies: ["TrainingDomain"]),
        .target(name: "TrainingRepositories", dependencies: ["TrainingDomain", "TrainingApplication"]),
        .target(name: "TrainingAdapters", dependencies: ["TrainingDomain", "TrainingApplication"]),
        .target(
            name: "TrainingInterface", dependencies: ["TrainingDomain"],
            resources: [.process("Localizable.xcstrings")]),
        .target(
            name: "TrainingPresentation",
            dependencies: ["TrainingDomain", "TrainingApplication", "TrainingRepositories"]),
        .testTarget(
            name: "TrainingAdapterTests", dependencies: ["TrainingAdapters", "TrainingApplication", "TrainingDomain"]),
        .testTarget(
            name: "TrainingPresentationTests",
            dependencies: ["TrainingPresentation", "TrainingApplication", "TrainingDomain", "TrainingRepositories"]),
        .testTarget(name: "TrainingInterfaceTests", dependencies: ["TrainingInterface", "TrainingDomain"]),
        .testTarget(name: "TrainingApplicationTests", dependencies: ["TrainingApplication", "TrainingDomain"]),
        .testTarget(name: "TrainingDomainTests", dependencies: ["TrainingDomain"]),
        .testTarget(
            name: "TrainingRepositoryTests",
            dependencies: ["TrainingRepositories", "TrainingApplication", "TrainingDomain"],
            resources: [.copy("Fixtures")]),
    ]
)
