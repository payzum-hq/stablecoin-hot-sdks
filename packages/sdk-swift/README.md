# StablecoinHotSubmit (Swift)

Swift Package for submitting listings to [stablecoin.hot](https://stablecoin.hot)
using an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Swift Package Index: ready to submit from the public GitHub repository
  (`.spi.yml` and the root `Package.swift` are in place).

## Install

In `Package.swift` (the manifest at the repository root exposes this package):

```swift
dependencies: [
    .package(url: "https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot.git", branch: "master")
],
targets: [
    .target(name: "App", dependencies: [
        .product(name: "StablecoinHotSubmit", package: "stablecoin.hot")
    ])
]
```

Or add it in Xcode via **File → Add Package Dependencies**.

Requirements: macOS 12 / iOS 15 / tvOS 15 / watchOS 8, or Linux with Swift 6.1+.
Older Linux toolchains are rejected at compile time because their
FoundationNetworking crashes on the API's `401` (`WWW-Authenticate: Bearer`) response.

## Usage

```swift
import StablecoinHotSubmit

let client = try SubmitClient(token: ProcessInfo.processInfo.environment["STABLECOIN_HOT_TOKEN"] ?? "")
let result = try await client.submit([
    "name": "Acme",
    "tagline": "Pay bills with USDC.",
    "website": "https://acme.example",
    "categories": ["payments"],
    "chains": ["base"],
    "stablecoins": ["usdc"],
    "country": "AR",
    "geo_focus": ["LATAM"],
    "contact_email": "founder@acme.example",
    "tier_requested": "free"
])
print(result.redirect, result.submissionId)
```

Failures throw `StablecoinHotError` with `status` (0 for network/timeout),
`code` (`rate_limited`, `invalid_payload`, `invalid_token`, …), `message`,
`issues` (raw JSON of each validation issue) and `body`. Requests are never retried.
