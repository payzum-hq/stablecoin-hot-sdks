// swift-tools-version: 5.9
// Swift Package for https://stablecoin.hot
// Source: https://github.com/payzum-hq/stablecoin-hot-sdks

import PackageDescription

let package = Package(
    name: "StablecoinHotSubmit",
    platforms: [
        .macOS(.v12),
        .iOS(.v15),
        .watchOS(.v8),
        .tvOS(.v15),
    ],
    products: [
        .library(name: "StablecoinHotSubmit", targets: ["StablecoinHotSubmit"]),
    ],
    targets: [
        .target(name: "StablecoinHotSubmit"),
        .testTarget(name: "StablecoinHotSubmitTests", dependencies: ["StablecoinHotSubmit"]),
    ]
)
