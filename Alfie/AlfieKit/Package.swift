// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "AlfieKit",
    platforms: [
        .iOS("17.4")
    ],
    products: [
        .library(
            name: "AccessibilityIdentifiers",
            targets: ["AccessibilityIdentifiers"]
        ),
        .library(
            name: "AppFeature",
            targets: ["AppFeature"]
        ),
        .library(
            name: "Bag",
            targets: ["Bag"]
        ),
        .library(
            name: "BFFGraph",
            targets: ["BFFGraph"]
        ),
        .library(
            name: "CategorySelector",
            targets: ["CategorySelector"]
        ),
        .library(
            name: "Core",
            targets: ["Core"]
        ),
        .library(
            name: "DebugMenu",
            targets: ["DebugMenu"]
        ),
        .library(
            name: "DeepLink",
            targets: ["DeepLink"]
        ),
        .library(
            name: "Home",
            targets: ["Home"]
        ),
        .library(
            name: "Mocks",
            targets: ["Mocks"]
        ),
        .library(
            name: "Model",
            targets: ["Model"]
        ),
        .library(
            name: "MyAccount",
            targets: ["MyAccount"]
        ),
        .library(
            name: "ProductDetails",
            targets: ["ProductDetails"]
        ),
        .library(
            name: "ProductListing",
            targets: ["ProductListing"]
        ),
        .library(
            name: "Scanner",
            targets: ["Scanner"]
        ),
        .library(
            name: "Search",
            targets: ["Search"]
        ),
        .library(
            name: "SharedUI",
            targets: ["SharedUI"]
        ),
        .library(
            name: "TabFlow",
            targets: ["TabFlow"]
        ),
        .library(
            name: "TestSeed",
            targets: ["TestSeed"]
        ),
        .library(
            name: "TestUtils",
            targets: ["TestUtils"]
        ),
        .library(
            name: "Utils",
            targets: ["Utils"]
        ),
        .library(
            name: "Web",
            targets: ["Web"]
        ),
        .library(
            name: "Wishlist",
            targets: ["Wishlist"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-collections", exact: "1.1.4"),
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", exact: "1.18.3"),
        .package(url: "https://github.com/apollographql/apollo-ios.git", exact: "1.19.0"),
        .package(url: "https://github.com/braze-inc/braze-swift-sdk", exact: "11.9.0"),
        .package(url: "https://github.com/firebase/firebase-ios-sdk.git", exact: "11.11.0"),
        .package(url: "https://github.com/kean/Nuke.git", exact: "12.8.0"),
        .package(url: "https://github.com/Mindera/Alicerce.git", exact: "0.18.0"),
        .package(url: "https://github.com/Mindera/SwiftGenPlugin", exact: "6.6.4-mindera.1"),
        .package(url: "https://github.com/onmyway133/EasyStash.git", exact: "1.1.9"),
        .package(url: "https://github.com/pointfreeco/combine-schedulers", exact: "1.0.3"),
    ],
    targets: [
        .target(
            name: "AccessibilityIdentifiers"
        ),

        .target(
            name: "AppFeature",
            dependencies: [
                "AccessibilityIdentifiers",
                "Bag",
                "CategorySelector",
                "Core",
                "Home",
                "Mocks",
                "Model",
                "Scanner",
                "Search",
                "SharedUI",
                "Utils",
                "Wishlist",
                .product(name: "CombineSchedulers", package: "combine-schedulers"),
                .product(name: "OrderedCollections", package: "swift-collections"),
            ]
        ),

        .target(
            name: "Bag",
            dependencies: [
                "Model",
                "ProductDetails",
                "SharedUI",
                "Web",
                .product(name: "CombineSchedulers", package: "combine-schedulers"),
            ]
        ),

        .target(
            name: "BFFGraph",
            dependencies: [
                .product(name: "Apollo", package: "apollo-ios"),
                .product(name: "ApolloAPI", package: "apollo-ios"),
                .product(name: "ApolloTestSupport", package: "apollo-ios"),
            ]
        ),

        .target(
            name: "CategorySelector",
            dependencies: [
                "AccessibilityIdentifiers",
                "Core",
                "Model",
                "MyAccount",
                "ProductDetails",
                "ProductListing",
                "Scanner",
                "Search",
                "SharedUI",
                "TabFlow",
                "Utils",
                "Web",
                "Wishlist",
                .product(name: "OrderedCollections", package: "swift-collections"),
            ]
        ),

        .target(
            name: "Core",
            dependencies: [
                "BFFGraph",
                "EasyStash",
                "Model",
                "Utils",
                .product(name: "AlicerceLogging", package: "Alicerce"),
                .product(name: "BrazeKit", package: "braze-swift-sdk"),
                .product(name: "CombineSchedulers", package: "combine-schedulers"),
                .product(name: "FirebaseAnalytics", package: "firebase-ios-sdk"),
                .product(name: "FirebaseCrashlytics", package: "firebase-ios-sdk"),
                .product(name: "FirebaseRemoteConfig",package: "firebase-ios-sdk"),
                .product(name: "Nuke", package: "nuke"),
                .product(name: "NukeUI", package: "nuke"),
            ]
        ),

        .target(
            name: "DebugMenu",
            dependencies: [
                "AccessibilityIdentifiers",
                "Core",
                "Mocks",
                "Model",
                "SharedUI",
                "Utils",
            ]
        ),

        .target(
            name: "DeepLink",
            dependencies: [
                "Core",
                "Model",
            ],
            swiftSettings: [
                .unsafeFlags(["-enable-bare-slash-regex"])
            ]
        ),

        .target(
            name: "Home",
            dependencies: [
                "AccessibilityIdentifiers",
                "Core",
                "DebugMenu",
                "Model",
                "MyAccount",
                "ProductDetails",
                "ProductListing",
                "Scanner",
                "Search",
                "SharedUI",
                "TabFlow",
                "Utils",
                "Web",
                "Wishlist",
            ],
            resources: [
                .process("Resources/HomeAssets.xcassets")
            ]
        ),

        .target(
            name: "Mocks",
            dependencies: [
                "Core",
                "Model",
                "Utils",
                .product(name: "AlicerceLogging", package: "Alicerce"),
                .product(name: "Nuke", package: "nuke"),
            ]
        ),
        
        .target(
            name: "Model",
            dependencies: [
                "Utils",
                .product(name: "AlicerceAnalytics", package: "Alicerce"),
                .product(name: "AlicerceLogging", package: "Alicerce"),
                .product(name: "OrderedCollections", package: "swift-collections"),
            ]
        ),


        .target(
            name: "MyAccount",
            dependencies: [
                "AccessibilityIdentifiers",
                "DebugMenu",
                "Model",
                "SharedUI",
            ]
        ),

        .target(
            name: "ProductDetails",
            dependencies: [
                "AccessibilityIdentifiers",
                "Core",
                "Model",
                "SharedUI",
                "Web",
            ]
        ),

        .target(
            name: "ProductListing",
            dependencies: [
                "AccessibilityIdentifiers",
                "Core",
                "Model",
                "ProductDetails",
                "Search",
                "SharedUI",
                "Utils",
            ]
        ),

        .target(
            name: "Scanner",
            dependencies: [
                "AccessibilityIdentifiers",
                "Core",
                "Mocks",
                "Model",
                "SharedUI",
                "Utils",
                .product(name: "AlicerceLogging", package: "Alicerce"),
            ]
        ),

        .target(
            name: "Search",
            dependencies: [
                "AccessibilityIdentifiers",
                "Model",
                "SharedUI",
                "Utils",
                .product(name: "CombineSchedulers", package: "combine-schedulers"),
            ]
        ),

        .target(
            name: "SharedUI",
            dependencies: [
                "AccessibilityIdentifiers",
                "Core",
                "Mocks",
                "Model",
                "Utils",
                .product(name: "AlicerceLogging", package: "Alicerce"),
            ],
            // Committed DTCG JSON (input to Tools/DesignTokenGen) is not compiled/bundled —
            // only the generated Swift under GeneratedTokens/ is a normal source.
            exclude: ["DesignTokens"],
            resources: [
                .copy("Theme/Typography/Resources/LibreBaskerville-OFL.txt"),
                .copy("Theme/Components/Loader/spin.gif"),
                .process("Theme/Images/ThemedImages.xcassets"),
                .process("Theme/Icons/Icons.xcassets"),
                .process("Theme/Typography/Resources/Fonts.xcassets"),
                .process("Resources/Localization/L10n.xcstrings")
            ]
        ),
        
        .target(
            name: "TabFlow",
            dependencies: [
                "Model",
                "ProductDetails",
                "ProductListing",
                "Scanner",
                "Search",
                "Web",
            ]
        ),

        .target(
            name: "TestSeed"
        ),

        .target(
            name: "TestUtils",
            dependencies: [
                "Model",
                .product(name: "CombineSchedulers", package: "combine-schedulers"),
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            ]
        ),

        .target(
            name: "Utils",
            dependencies: [
                "AccessibilityIdentifiers",
            ]
        ),

        .target(
            name: "Web",
            dependencies: [
                "Model",
                "SharedUI",
                "Utils",
            ]
        ),

        .target(
            name: "Wishlist",
            dependencies: [
                "AccessibilityIdentifiers",
                "Core",
                "Model",
                "ProductDetails",
                "SharedUI",
                "Web",
            ]
        ),

        .testTarget(
            name: "AppFeatureTests",
            dependencies: [
                "AppFeature",
                "Mocks",
                "TestUtils",
                .product(name: "CombineSchedulers", package: "combine-schedulers"),
            ]
        ),

        .testTarget(
            name: "BagTests",
            dependencies: [
                "Bag",
                "Mocks",
                // The bag's routes are `ProductDetails` types, so asserting where a row navigates
                // names them directly rather than relying on `Bag` re-exporting them.
                "ProductDetails",
                "TestUtils",
                .product(name: "CombineSchedulers", package: "combine-schedulers"),
            ]
        ),

        .testTarget(
            name: "BFFGraphTests",
            dependencies: [
                "BFFGraph",
                "Core",
            ]
        ),

        .testTarget(
            name: "CategorySelectorTests",
            dependencies: [
                "CategorySelector",
                "Mocks",
                "MyAccount",
                "ProductDetails",
                "ProductListing",
                "Scanner",
                "Search",
                "TestUtils",
                "Web",
                "Wishlist",
            ]
        ),

        .testTarget(
            name: "CoreTests",
            dependencies: [
                "Core",
                "Mocks",
                "TestUtils",
            ]
        ),

        .testTarget(
            name: "DebugMenuTests",
            dependencies: [
                "DebugMenu",
                "TestUtils",
            ]
        ),

        .testTarget(
            name: "DeepLinkTests",
            dependencies: [
                "DeepLink",
                "Mocks",
                "TestUtils",
            ]
        ),

        .testTarget(
            name: "BFFIntegrationTests",
            dependencies: [
                "AppFeature",
                "Bag",
                "Core",
                "Model",
                "Mocks",
                "TestSeed",
                "TestUtils",
            ]
        ),

        .testTarget(
            name: "ModelTests",
            dependencies: [
                "Model",
                "Mocks",
                "TestUtils",
            ]
        ),

        .testTarget(
            name: "ProductDetailsTests",
            dependencies: [
                "ProductDetails",
                "Mocks",
                "TestUtils",
            ]
        ),

        .testTarget(
            name: "ProductListingTests",
            dependencies: [
                "Core",
                "ProductListing",
                "Mocks",
                "TestUtils",
            ]
        ),

        .testTarget(
            name: "ScannerTests",
            dependencies: [
                "Core",
                "DeepLink",
                "Mocks",
                "Scanner",
                "SharedUI",
                "TestUtils",
            ]
        ),

        .testTarget(
            name: "SearchTests",
            dependencies: [
                "Core",
                "Mocks",
                "Search",
                "TestUtils",
                .product(name: "CombineSchedulers", package: "combine-schedulers"),
            ]
        ),

        .testTarget(
            name: "SharedUITests",
            dependencies: [
                "Mocks",
                "SharedUI",
                "TestUtils",
            ],
            swiftSettings: [
                .unsafeFlags(["-enable-bare-slash-regex"])
            ]
        ),

        .testTarget(
            name: "TabFlowTests",
            dependencies: [
                "Mocks",
                "Model",
                "ProductDetails",
                "ProductListing",
                "Scanner",
                "Search",
                "TabFlow",
                "TestUtils",
                "Web",
            ]
        ),

        .testTarget(
            name: "WebTests",
            dependencies: [
                "Mocks",
                "TestUtils",
                "Web",
            ]
        ),

        .testTarget(
            name: "HomeTests",
            dependencies: [
                "Home",
                "Mocks",
                "MyAccount",
                "ProductDetails",
                "ProductListing",
                "Scanner",
                "Search",
                "TestUtils",
                "Web",
                "Wishlist",
            ]
        ),

        .testTarget(
            name: "MyAccountTests",
            dependencies: [
                "MyAccount",
                "Mocks",
                "TestUtils",
            ]
        ),

        .testTarget(
            name: "WishlistTests",
            dependencies: [
                "Wishlist",
                "Mocks",
                "TestUtils",
            ]
        ),

        .testTarget(
            name: "UtilsTests",
            dependencies: [
                "Utils",
            ]
        ),
    ]
)
