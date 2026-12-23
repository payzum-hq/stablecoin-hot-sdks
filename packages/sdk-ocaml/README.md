# stablecoin_hot_submit (OCaml)

OCaml SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot)
using an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- opam: https://opam.ocaml.org/packages/stablecoin_hot_submit/

## Install

```bash
opam install stablecoin_hot_submit
```

## Usage

```ocaml
open Stablecoin_hot_submit

let () =
  let client =
    match create ~token:(Sys.getenv "STABLECOIN_HOT_TOKEN") () with
    | Ok c -> c
    | Error e -> failwith e.body
  in
  let payload =
    Yojson.Safe.from_string
      {|{"name":"Acme","tagline":"Pay bills with USDC.","website":"https://acme.example",
         "categories":["payments"],"chains":["base"],"stablecoins":["usdc"],"country":"AR",
         "geo_focus":["LATAM"],"contact_email":"founder@acme.example","tier_requested":"free"}|}
  in
  match Lwt_main.run (submit client payload) with
  | Ok r -> Printf.printf "%s %s\n" r.redirect r.submission_id
  | Error e -> Printf.eprintf "failed: %s (%d)\n" e.code e.status
```

`create` accepts `?base_url` (default `https://stablecoin.hot`) and `?timeout`
(seconds, default `15.0`). `submit` never raises: failures come back as
`Error { status; code; issues; body }`, where `status` is `0` for network,
timeout and argument errors. HTTPS uses `tls-lwt` with certificate verification
against the system trust store (`ca-certs`). Redirects are not followed.

## Development

```bash
opam install . --deps-only --with-test
dune build @all
dune test                       # stub-transport unit tests, no network
dune exec test/live_check.exe   # live TLS check: expects 401 invalid_token
```
