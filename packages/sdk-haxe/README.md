# stablecoin-hot-submit (Haxe)

Haxe SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) using
an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Haxelib: https://lib.haxe.org/p/stablecoin-hot-submit/

## Install

```bash
haxelib install stablecoin-hot-submit
```

## Usage

```haxe
import stablecoin.SubmitClient;

class Main {
  static function main() {
    var client = new SubmitClient("STABLECOIN_HOT_TOKEN");
    client.submit({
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
    }, function(outcome) {
      switch (outcome) {
        case Success(result): trace(result.redirect + " " + result.submissionId);
        case Failure(error): trace("failed: " + error.status + " " + error.code);
      }
    });
  }
}
```

`new SubmitClient(token, ?baseUrl, ?timeoutMs)` throws
`haxe.exceptions.ArgumentException` for a blank token, a non-http(s) base URL
or a non-positive timeout. `submit` calls back exactly once with
`Success({redirect, submissionId})` or `Failure({status, code, issues, body})`;
`status` is `0` for network and timeout errors.

Uses `haxe.Http`. HTTPS requires a target with SSL support (eval/interp, hl,
cpp, java, php, python, js; neko/cpp with `-lib hxssl`). On sys targets the
call is synchronous and `timeoutMs` applies to the socket; the eval/interp
runtime ignores socket timeouts, so prefer a compiled target in production.

## Development

```bash
haxe -cp src -cp test -main Main --interp   # offline mapping tests + live TLS check (expects 401)
haxe -cp src -cp test -main TimeoutTest -neko /tmp/t.n && neko /tmp/t.n   # timeout mapping
```
