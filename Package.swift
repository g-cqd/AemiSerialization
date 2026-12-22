// swift-tools-version: 6.4
import CompilerPluginSupport
import PackageDescription

let strictSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .strictMemorySafety(),
    .treatAllWarnings(as: .error)
]

let package = Package(
    name: "AemiSerialization",
    platforms: [.macOS(.v15), .iOS(.v18), .tvOS(.v18), .watchOS(.v11), .visionOS(.v2)],
    products: [
        .library(name: "AemiSerialization", targets: ["AemiSerialization"]),
        .library(name: "AemiSerializationJSON", targets: ["AemiSerializationJSON"]),
        .library(name: "AemiSerializationProtobuf", targets: ["AemiSerializationProtobuf"]),
        .library(name: "AemiSerializationHMMML", targets: ["AemiSerializationHMMML"]),
        .library(name: "AemiSerializationCSV", targets: ["AemiSerializationCSV"])
    ],
    dependencies: [
        .package(url: "https://github.com/g-cqd/Aemi.git", from: "0.1.14"),
        .package(url: "https://github.com/g-cqd/AemiJSON.git", from: "0.2.12"),
        .package(url: "https://github.com/g-cqd/AemiProtobuf.git", from: "0.1.6"),
        .package(url: "https://github.com/g-cqd/AemiHMMML.git", from: "0.1.6"),
        .package(url: "https://github.com/g-cqd/AemiCSV.git", from: "1.1.6"),
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "603.0.0" ..< "605.0.0")
    ],
    targets: [
        .macro(
            name: "AemiSerializationMacros",
            dependencies: [
                .product(name: "AemiMacroSupport", package: "Aemi"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax")
            ],
            swiftSettings: [
                .enableUpcomingFeature("ExistentialAny"),
                .treatAllWarnings(as: .error)
            ]
        ),
        .target(
            name: "AemiSerialization",
            dependencies: [
                "AemiSerializationMacros",
                .product(name: "AemiKernel", package: "Aemi"),
                .product(name: "AemiJSONCodable", package: "AemiJSON")
            ],
            swiftSettings: strictSettings
        ),
        .target(
            name: "AemiSerializationJSON",
            dependencies: [
                "AemiSerialization",
                .product(name: "AemiKernel", package: "Aemi"),
                .product(name: "AemiJSON", package: "AemiJSON"),
                .product(name: "AemiJSONCodable", package: "AemiJSON")
            ],
            swiftSettings: strictSettings
        ),
        .target(
            name: "AemiSerializationProtobuf",
            dependencies: [
                "AemiSerialization",
                .product(name: "AemiProtobuf", package: "AemiProtobuf"),
                .product(name: "AemiProtobufCore", package: "AemiProtobuf")
            ],
            swiftSettings: strictSettings
        ),
        .target(
            name: "AemiSerializationHMMML",
            dependencies: [
                "AemiSerialization",
                .product(name: "AemiHMMML", package: "AemiHMMML")
            ],
            swiftSettings: strictSettings
        ),
        .target(
            name: "AemiSerializationCSV",
            dependencies: [
                "AemiSerialization",
                .product(name: "CSV", package: "AemiCSV")
            ],
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "AemiSerializationTests",
            dependencies: [
                "AemiSerialization",
                "AemiSerializationJSON",
                "AemiSerializationProtobuf",
                "AemiSerializationHMMML",
                "AemiSerializationCSV"
            ],
            swiftSettings: [
                .enableUpcomingFeature("ExistentialAny"),
                .strictMemorySafety(),
                .treatAllWarnings(as: .error)
            ]
        ),
        .testTarget(
            name: "AemiSerializationMacrosTests",
            dependencies: [
                "AemiSerializationMacros",
                .product(name: "SwiftSyntaxMacrosTestSupport", package: "swift-syntax")
            ],
            swiftSettings: [
                .enableUpcomingFeature("ExistentialAny"),
                .treatAllWarnings(as: .error)
            ]
        )
    ]
)
