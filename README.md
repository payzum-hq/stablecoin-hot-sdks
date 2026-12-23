# stablecoin.hot Submit SDKs

Official client libraries to submit businesses and products to the
[stablecoin.hot](https://stablecoin.hot) directory programmatically, without using
the web form.

- Homepage: https://stablecoin.hot
- Developer portal (Google sign-in + API tokens): https://stablecoin.hot/developers/
- Source mirror: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot

## How it works

Create an API token at https://stablecoin.hot/developers/ after signing in with
Google, then call:

`POST https://stablecoin.hot/api/v1/submit` with `Authorization: Bearer <token>`

All packages in [`packages/`](./packages/) follow the same contract (see
[`packages/README.md`](./packages/README.md)): typed errors, 15s default timeout,
no automatic retries (submissions are rate-limited), and the same JSON payload as
the web form.

## Packages

| Language | Registry | Package | Directory |
|---|---|---|---|
| JavaScript / TypeScript | npm + JSR | `stablecoin-hot-submit` / `@stablecoin-hot/submit` | [`sdk-js`](./packages/sdk-js/) |
| Python | PyPI | `stablecoin-hot-submit` | [`sdk-python`](./packages/sdk-python/) |
| Rust | crates.io | `stablecoin-hot-submit` | [`sdk-rust`](./packages/sdk-rust/) |
| Java | Maven Central | `hot.stablecoin:submit-sdk` | [`sdk-java`](./packages/sdk-java/) |
| Kotlin | Maven Central | `hot.stablecoin:submit-sdk-kotlin` | [`sdk-kotlin`](./packages/sdk-kotlin/) |
| C# / .NET | NuGet | `StablecoinHot.Submit` | [`sdk-dotnet`](./packages/sdk-dotnet/) |
| PHP | Packagist | `stablecoin-hot/submit-sdk` | [`sdk-php`](./packages/sdk-php/) |
| Ruby | RubyGems | `stablecoin-hot-submit` | [`sdk-ruby`](./packages/sdk-ruby/) |
| Dart / Flutter | pub.dev | `stablecoin_hot_submit` | [`sdk-dart`](./packages/sdk-dart/) |
| Elixir | Hex.pm | `stablecoin_hot_submit` | [`sdk-elixir`](./packages/sdk-elixir/) |
| Erlang | Hex.pm | `stablecoin_hot_submit_erl` | [`sdk-erlang`](./packages/sdk-erlang/) |
| Gleam | Hex.pm | `stablecoin_hot_submit_gleam` | [`sdk-gleam`](./packages/sdk-gleam/) |
| Perl | CPAN | `Stablecoin::Hot::Submit` | [`sdk-perl`](./packages/sdk-perl/) |
| Swift | SwiftPM / Swift Package Index | `StablecoinHotSubmit` | [`sdk-swift`](./packages/sdk-swift/) |
| Lua | LuaRocks | `stablecoin-hot-submit` | [`sdk-lua`](./packages/sdk-lua/) |
| R | CRAN | `stablecoinhot` | [`sdk-r`](./packages/sdk-r/) |
| Julia | General Registry | `StablecoinHotSubmit` | [`sdk-julia`](./packages/sdk-julia/) |
| Clojure | Clojars | `hot.stablecoin/stablecoin-hot-submit` | [`sdk-clojure`](./packages/sdk-clojure/) |
| PowerShell | PowerShell Gallery | `StablecoinHotSubmit` | [`sdk-powershell`](./packages/sdk-powershell/) |
| Nim | Nimble | `stablecoin_hot_submit` | [`sdk-nim`](./packages/sdk-nim/) |
| Racket | Racket package catalog | `stablecoin-hot-submit` | [`sdk-racket`](./packages/sdk-racket/) |
| D | DUB | `stablecoin-hot-submit` | [`sdk-d`](./packages/sdk-d/) |
| Haskell | Hackage | `stablecoin-hot-submit` | [`sdk-haskell`](./packages/sdk-haskell/) |
| OCaml | opam | `stablecoin_hot_submit` | [`sdk-ocaml`](./packages/sdk-ocaml/) |
| Elm | Elm package registry | `stablecoin-hot/submit` | [`sdk-elm`](./packages/sdk-elm/) |
| PureScript | PureScript Registry / Pursuit | `stablecoin-hot-submit` | [`sdk-purescript`](./packages/sdk-purescript/) |
| Haxe | Haxelib | `stablecoin-hot-submit` | [`sdk-haxe`](./packages/sdk-haxe/) |
| Ballerina | Ballerina Central | `stablecoin/hot_submit` | [`sdk-ballerina`](./packages/sdk-ballerina/) |
| Ada | Alire | `stablecoin_hot_submit` | [`sdk-ada`](./packages/sdk-ada/) |

## License

MIT
