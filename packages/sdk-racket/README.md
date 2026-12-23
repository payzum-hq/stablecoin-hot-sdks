# stablecoin_hot_submit (Racket)

Racket SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot)
using an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Racket package catalog: https://pkgs.racket-lang.org/package/stablecoin-hot-submit

## Install

```bash
raco pkg install stablecoin-hot-submit
# local checkout:
raco pkg install --link packages/sdk-racket
```

## Usage

```racket
#lang racket/base
(require stablecoin_hot_submit/main)

(define client (new-client (getenv "STABLECOIN_HOT_TOKEN")))
(define result
  (client-submit client
                 (hasheq 'name "Acme"
                         'tagline "Pay bills with USDC."
                         'website "https://acme.example"
                         'categories (list "payments")
                         'chains (list "base")
                         'stablecoins (list "usdc")
                         'country "AR"
                         'geo_focus (list "LATAM")
                         'contact_email "founder@acme.example"
                         'tier_requested "free")))
(printf "~a ~a\n" (hash-ref result 'redirect) (hash-ref result 'submission-id))
```

Failures raise `stablecoin-hot-error` (a subtype of `exn:fail`) with
`stablecoin-hot-error-status` (0 for network/timeout),
`stablecoin-hot-error-code` (`invalid_token`, `rate_limited`,
`invalid_payload`, `timeout`, `network_error`, ...),
`stablecoin-hot-error-issues` and `stablecoin-hot-error-body`. HTTPS
certificates are verified; requests are never retried.

## Test

```bash
racket tests/test-client.rkt
```
