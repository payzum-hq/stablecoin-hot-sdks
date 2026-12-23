# stablecoin-hot-submit (Clojure)

Clojure SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot)
using an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Clojars: https://clojars.org/hot.stablecoin/stablecoin-hot-submit

Requires Java 11+ (uses `java.net.http.HttpClient`).

## Install

Leiningen:

```clojure
[hot.stablecoin/stablecoin-hot-submit "0.1.0"]
```

deps.edn:

```clojure
hot.stablecoin/stablecoin-hot-submit {:mvn/version "0.1.0"}
```

## Usage

```clojure
(require '[stablecoin-hot-submit.core :as sdk])

(def client (sdk/new-client (System/getenv "STABLECOIN_HOT_TOKEN")))
(sdk/submit client {:name "Acme"
                    :tagline "Pay bills with USDC."
                    :website "https://acme.example"
                    :categories ["payments"]
                    :chains ["base"]
                    :stablecoins ["usdc"]
                    :country "AR"
                    :geo_focus ["LATAM"]
                    :contact_email "founder@acme.example"
                    :tier_requested "free"})
;; => {:redirect "/directory/submit/thanks/" :submission_id "..."}
```

Failures throw `ex-info` whose `ex-data` is `{:status :code :issues :body}`:
`status` is 0 for network/timeout failures, `code` is the API error
(`invalid_token`, `rate_limited`, `invalid_payload`, ...) or `timeout` /
`network_error`. Requests are never retried.

## Test

```bash
clojure -M:test
```
