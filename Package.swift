// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "pointfreeco-swift-clocks",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Clocks", targets: ["Clocks"])
    ],
    traits: [
        .trait(
            name: "IssueReporting",
            description: "A placeholder for Clocks 2.0. This trait has no effect and is not meant to be used until then."
        )
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/clock", branch: "main"),
        .package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main"),
        .package(url: "https://github.com/rule-forks/pointfreeco-swift-concurrency-extras", branch: "main"),
        .package(url: "https://github.com/rule-forks/pointfreeco-swift-issue-reporting", branch: "main"),
    ],
    targets: [
        .target(
            name: "Clocks",
            dependencies: [
                .product(name: "Clock Concurrency", package: "clock"),
                .product(name: "ConcurrencyExtras", package: "pointfreeco-swift-concurrency-extras"),
                .product(name: "IssueReporting", package: "pointfreeco-swift-issue-reporting"),
            ]
        ),
        .testTarget(
            name: "ClocksTests",
            dependencies: [
                .target(name: "Clocks"),
                .product(name: "ConcurrencyExtras", package: "pointfreeco-swift-concurrency-extras"),
            ]
        ),
        .testTarget(
            name: "Clocks Fork Tests",
            dependencies: [
                .target(name: "Clocks"),
                .product(name: "ConcurrencyExtras", package: "pointfreeco-swift-concurrency-extras"),
                .product(name: "IssueReporting", package: "pointfreeco-swift-issue-reporting"),
                .product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions"),
            ],
            path: "Fork Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro, .test].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}

for target in package.targets where target.type == .test {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("ImmutableWeakCaptures"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
        ]
}
