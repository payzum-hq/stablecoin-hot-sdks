# stablecoin_hot_submit_gleam (Gleam)

Gleam SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot)
using an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Hex: https://hex.pm/packages/stablecoin_hot_submit_gleam

The Hex name `stablecoin_hot_submit` belongs to the Elixir SDK
(`packages/sdk-elixir`); Hex package names are global, so this package is
published as `stablecoin_hot_submit_gleam`. Erlang target only.

## Install

```sh
gleam add stablecoin_hot_submit_gleam
```

## Usage

```gleam
import gleam/io
import gleam/json
import stablecoin_hot_submit_gleam as sdk

pub fn main() {
  let assert Ok(client) = sdk.new_client("STABLECOIN_HOT_TOKEN")
  let payload =
    json.object([
      #("name", json.string("Acme")),
      #("tagline", json.string("Pay bills with USDC.")),
      #("website", json.string("https://acme.example")),
      #("categories", json.array(["payments"], of: json.string)),
      #("contact_email", json.string("founder@acme.example")),
      #("tier_requested", json.string("free")),
    ])
  case sdk.submit(client, payload) {
    Ok(result) -> io.println(result.redirect <> " " <> result.submission_id)
    Error(e) -> io.println("failed: " <> e.code)
  }
}
```

`new_client_with_options(token, base_url, timeout_ms)` overrides the defaults
(`https://stablecoin.hot`, `15_000` ms). Errors are `SubmitError(status, code,
issues, body)`, where `status` is `0` for network, timeout and argument errors.
TLS certificates are verified and redirects are not followed.

## Development

```sh
gleam format --check src test
gleam build --warnings-as-errors
gleam test   # offline mapping tests + one live TLS check (expects 401)
```
