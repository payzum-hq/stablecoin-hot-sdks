# stablecoin-hot-submit (Kotlin)

Kotlin/JVM SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot)
using an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Maven Central: `hot.stablecoin:submit-sdk-kotlin:0.1.0`

## Install

```kotlin
dependencies {
    implementation("hot.stablecoin:submit-sdk-kotlin:0.1.0")
}
```

## Usage

```kotlin
import hot.stablecoin.submit.StablecoinHotException
import hot.stablecoin.submit.SubmitClient

fun main() {
    val client = SubmitClient(System.getenv("STABLECOIN_HOT_TOKEN") ?: error("STABLECOIN_HOT_TOKEN is not set"))
    try {
        val result = client.submit(mapOf(
            "name" to "Acme",
            "tagline" to "Pay bills with USDC.",
            "website" to "https://acme.example",
            "categories" to listOf("payments"),
            "chains" to listOf("base"),
            "stablecoins" to listOf("usdc"),
            "country" to "AR",
            "geo_focus" to listOf("LATAM"),
            "contact_email" to "founder@acme.example",
            "tier_requested" to "free",
        ))
        println("${result.redirect} ${result.submissionId}")
    } catch (e: StablecoinHotException) {
        println("failed: ${e.status} ${e.code} ${e.issues}")
    }
}
```

`SubmitClient(token, baseUrl = "https://stablecoin.hot", timeoutMs = 15_000)`
validates its arguments with `IllegalArgumentException`. `submit` throws
`StablecoinHotException` with `status` (0 for network/timeout), `code`,
`issues` and `rawBody`. Transport is the JDK `HttpClient` (JVM trust store,
system proxy selector, no redirects); there are no runtime dependencies.

## Development

```bash
gradle build test   # mock-server tests + one live TLS check (expects 401)
```
