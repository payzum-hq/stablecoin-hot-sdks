# stablecoin/hot_submit (Ballerina)

Ballerina SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot)
using an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Ballerina Central: https://central.ballerina.io/stablecoin/hot_submit

## Install

```ballerina
import stablecoin/hot_submit;
```

`bal build` pulls the package from Ballerina Central automatically.

## Usage

```ballerina
import ballerina/io;
import stablecoin/hot_submit;

public function main() returns error? {
    hot_submit:Client client = check new ("STABLECOIN_HOT_TOKEN");
    hot_submit:SubmitResult|hot_submit:SubmitError result = client->submit({
        name: "Acme",
        tagline: "Pay bills with USDC.",
        website: "https://acme.example",
        categories: ["payments"],
        chains: ["base"],
        stablecoins: ["usdc"],
        country: "AR",
        geo_focus: ["LATAM"],
        contact_email: "founder@acme.example",
        tier_requested: "free"
    });
    if result is hot_submit:SubmitError {
        io:println("failed: ", result.status, " ", result.code);
    } else {
        io:println(result.redirect, " ", result.submission_id);
    }
}
```

`new hot_submit:Client(token, baseUrl = "https://stablecoin.hot", timeoutSeconds = 15)`
returns an `error` for a blank token, a non-http(s) base URL or a non-positive
timeout. `submit` returns `SubmitResult` or `SubmitError {status, code, issues, body}`
(`status` is `0` for network and timeout failures). HTTPS certificates are
verified and redirects are not followed.

## Development

```bash
bal build
bal test   # local mock-service tests + one live TLS check (expects 401)
```
