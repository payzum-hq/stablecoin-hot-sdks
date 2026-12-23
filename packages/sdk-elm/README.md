# stablecoin-hot/submit (Elm)

Elm SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) using
an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Elm packages: https://package.elm-lang.org/packages/stablecoin-hot/submit/latest

The Elm package registry only publishes from GitHub repositories named after the
package, so releases are pushed from a public mirror `stablecoin-hot/submit`
containing this directory.

## Install

```bash
elm install stablecoin-hot/submit
```

## Usage

```elm
import Json.Encode as Encode
import StablecoinHotSubmit


type Msg
    = SubmitDone (Result StablecoinHotSubmit.Error StablecoinHotSubmit.SubmitResult)


submitCmd : String -> Cmd Msg
submitCmd token =
    StablecoinHotSubmit.submit
        { token = token
        , baseUrl = StablecoinHotSubmit.defaultBaseUrl
        , timeoutMs = StablecoinHotSubmit.defaultTimeoutMs
        , payload =
            Encode.object
                [ ( "name", Encode.string "Acme" )
                , ( "tagline", Encode.string "Pay bills with USDC." )
                , ( "website", Encode.string "https://acme.example" )
                , ( "categories", Encode.list Encode.string [ "payments" ] )
                , ( "contact_email", Encode.string "founder@acme.example" )
                , ( "tier_requested", Encode.string "free" )
                ]
        , onResult = SubmitDone
        }
```

The request is sent with `Authorization: Bearer <token>`. Errors carry
`status` (`0` for network, timeout and argument errors), `code`, `issues` and
the raw `body`. TLS and proxies are handled by the browser. Do not ship a
private token inside a public web page.

## Development

```bash
elm-format --validate src tests
elm make --docs=docs.json
elm-test
```
