# stablecoin_hot_submit (Nim)

Nim SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) using
an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Nimble: https://nimble.directory/pkg/stablecoin_hot_submit

## Install

```bash
nimble install stablecoin_hot_submit
```

The API is HTTPS-only, so compile with OpenSSL enabled: `nim c -d:ssl app.nim`
(the module raises a compile-time error otherwise).

## Usage

```nim
import std/[json, os]
import stablecoin_hot_submit

let client = newClient(getEnv("STABLECOIN_HOT_TOKEN"))
let result = client.submit(%*{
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
})
echo result.redirect, " ", result.submissionId
```

Failures raise `StablecoinHotError` with `status` (0 for network/timeout),
`code` (`invalid_token`, `rate_limited`, `invalid_payload`, `timeout`,
`network_error`, ...), `issues` and the raw `body`. Requests are never retried.

## Test

```bash
nimble test
```
