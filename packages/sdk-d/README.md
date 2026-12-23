# stablecoin-hot-submit (D)

D SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) using an
API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- DUB: https://code.dlang.org/packages/stablecoin-hot-submit

## Install

```json
{
  "dependencies": {
    "stablecoin-hot-submit": "~>0.1.0"
  }
}
```

## Usage

```d
import std.json : parseJSON;
import std.process : environment;
import std.stdio : writeln;
import stablecoin_hot_submit;

void main()
{
    auto client = new SubmitClient(environment["STABLECOIN_HOT_TOKEN"]);
    auto result = client.submit(parseJSON(`{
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
    }`));
    writeln(result.redirect, " ", result.submissionId);
}
```

Failures throw `StablecoinHotException` with `status` (0 for network/timeout),
`code` (`invalid_token`, `rate_limited`, `invalid_payload`, `timeout`,
`network_error`, ...), `issues` and the raw `body`. Requests are never retried.
`std.net.curl` needs libcurl at runtime.

## Test

```bash
dmd -I=source -of=test_client source/stablecoin_hot_submit.d tests/test_client.d && ./test_client
```
