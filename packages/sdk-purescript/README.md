# stablecoin-hot-submit (PureScript)

PureScript SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot)
using an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- PureScript Registry / Pursuit: https://pursuit.purescript.org/packages/purescript-stablecoin-hot-submit

## Install

```bash
spago install stablecoin-hot-submit
```

Requires a runtime with the global `fetch` API (Node.js 18+ or a browser).

## Usage

```purescript
module Main where

import Prelude

import Data.Argonaut.Core (fromArray, fromObject, fromString)
import Data.Either (Either(..))
import Data.Tuple (Tuple(..))
import Effect (Effect)
import Effect.Aff (launchAff_)
import Effect.Class.Console (log)
import Foreign.Object as Obj
import StablecoinHotSubmit (newClient, submit)

main :: Effect Unit
main = launchAff_ case newClient "STABLECOIN_HOT_TOKEN" of
  Left e -> log ("invalid client: " <> e.body)
  Right client -> do
    let
      payload = fromObject $ Obj.fromFoldable
        [ Tuple "name" (fromString "Acme")
        , Tuple "tagline" (fromString "Pay bills with USDC.")
        , Tuple "website" (fromString "https://acme.example")
        , Tuple "categories" (fromArray [ fromString "payments" ])
        , Tuple "contact_email" (fromString "founder@acme.example")
        , Tuple "tier_requested" (fromString "free")
        ]
    submit client payload >>= case _ of
      Left e -> log ("failed: " <> show e.status <> " " <> e.code)
      Right result -> log (result.redirect <> " " <> result.submissionId)
```

`newClientWith token baseUrl timeoutMs` overrides the defaults
(`https://stablecoin.hot`, `15000`). `submit` never throws: errors are
`{ status, code, issues, body }` with `status = 0` for network, timeout and
argument errors. Redirects are not followed; TLS is verified by the runtime.

## Development

```bash
spago build   # strict mode, pedantic dependency checks
spago test    # offline mapping tests, network failure/timeout tests, live TLS check (expects 401)
```
