# stablecoin.hot submit SDKs

Packages for languages that have a public package registry. Every package
targets the token-authenticated submit API:

`POST https://stablecoin.hot/api/v1/submit` with `Authorization: Bearer <token>`

Create a token after signing in with Google at https://stablecoin.hot/developers/.

| Language | Registry | Package | Package directory |
|---|---|---|---|
| JavaScript / TypeScript | npm + JSR | `stablecoin-hot-submit` / `@stablecoin-hot/submit` | [`sdk-js`](./sdk-js/) |
| Python | PyPI | `stablecoin-hot-submit` | [`sdk-python`](./sdk-python/) |
| Go | Go module proxy | `.../stablecoin.hot/packages/sdk-go` | [`sdk-go`](./sdk-go/) |
| Rust | crates.io | `stablecoin-hot-submit` | [`sdk-rust`](./sdk-rust/) |
| Java | Maven Central | `hot.stablecoin:submit-sdk` | [`sdk-java`](./sdk-java/) |
| C# / .NET | NuGet | `StablecoinHot.Submit` | [`sdk-dotnet`](./sdk-dotnet/) |
| PHP | Packagist | `stablecoin-hot/submit-sdk` | [`sdk-php`](./sdk-php/) |
| Ruby | RubyGems | `stablecoin-hot-submit` | [`sdk-ruby`](./sdk-ruby/) |
| Dart / Flutter | pub.dev | `stablecoin_hot_submit` | [`sdk-dart`](./sdk-dart/) |
| Elixir | Hex.pm | `stablecoin_hot_submit` | [`sdk-elixir`](./sdk-elixir/) |
| Perl | CPAN | `Stablecoin::Hot::Submit` | [`sdk-perl`](./sdk-perl/) |
| Swift | SwiftPM / Swift Package Index | `StablecoinHotSubmit` | [`sdk-swift`](./sdk-swift/) |
| Lua | LuaRocks | `stablecoin-hot-submit` | [`sdk-lua`](./sdk-lua/) |
| R | CRAN | `stablecoinhot` | [`sdk-r`](./sdk-r/) |
| Julia | General Registry | `StablecoinHotSubmit` | [`sdk-julia`](./sdk-julia/) |
| Clojure | Clojars | `hot.stablecoin/stablecoin-hot-submit` | [`sdk-clojure`](./sdk-clojure/) |
| PowerShell | PowerShell Gallery | `StablecoinHotSubmit` | [`sdk-powershell`](./sdk-powershell/) |
| Nim | Nimble | `stablecoin_hot_submit` | [`sdk-nim`](./sdk-nim/) |
| Racket | Racket package catalog | `stablecoin-hot-submit` | [`sdk-racket`](./sdk-racket/) |
| D | DUB | `stablecoin-hot-submit` | [`sdk-d`](./sdk-d/) |
| Kotlin | Maven Central | `hot.stablecoin:submit-sdk-kotlin` | [`sdk-kotlin`](./sdk-kotlin/) |
| Erlang | Hex.pm | `stablecoin_hot_submit_erl` | [`sdk-erlang`](./sdk-erlang/) |
| Gleam | Hex.pm | `stablecoin_hot_submit_gleam` | [`sdk-gleam`](./sdk-gleam/) |
| Haskell | Hackage | `stablecoin-hot-submit` | [`sdk-haskell`](./sdk-haskell/) |
| OCaml | opam | `stablecoin_hot_submit` | [`sdk-ocaml`](./sdk-ocaml/) |
| Elm | Elm package registry | `stablecoin-hot/submit` | [`sdk-elm`](./sdk-elm/) |
| PureScript | Pursuit | `stablecoin-hot-submit` | [`sdk-purescript`](./sdk-purescript/) |
| Haxe | Haxelib | `stablecoin-hot-submit` | [`sdk-haxe`](./sdk-haxe/) |
| Ballerina | Ballerina Central | `stablecoin/hot_submit` | [`sdk-ballerina`](./sdk-ballerina/) |
| Ada | Alire | `stablecoin_hot_submit` | [`sdk-ada`](./sdk-ada/) |

All packages link back to:

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks (mirror: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot)

## Shared behavior

- `SubmitClient(token, options)` with `baseUrl` default `https://stablecoin.hot`.
- `submit(payload)` posts the same JSON payload as the web form, without a Turnstile token.
- No automatic retries: a submission creates a review-queue row and is rate-limited.
- API error codes are exposed on the client error (`rate_limited`, `invalid_payload`,
  `invalid_token`, `website_unreachable`, …), along with the HTTP status and raw body.

## Not included

Languages without a central package registry are not separate SDK packages here; they
can call the same HTTP endpoint directly.
