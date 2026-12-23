# stablecoin_hot_submit_erl (Erlang)

Erlang SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot)
using an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Hex: https://hex.pm/packages/stablecoin_hot_submit_erl

The Hex name `stablecoin_hot_submit` belongs to the Elixir SDK
(`packages/sdk-elixir`); Hex package names are global across Erlang, Elixir and
Gleam, so this package is published as `stablecoin_hot_submit_erl`.

Requires OTP 27+ (uses the built-in `json` module; no runtime dependencies).

## Install

```erlang
%% rebar.config
{deps, [{stablecoin_hot_submit_erl, "0.1.0"}]}.
```

## Usage

```erlang
{ok, Client} = stablecoin_hot_submit_erl:new_client(<<"STABLECOIN_HOT_TOKEN">>),
Payload = #{<<"name">> => <<"Acme">>,
            <<"tagline">> => <<"Pay bills with USDC.">>,
            <<"website">> => <<"https://acme.example">>,
            <<"categories">> => [<<"payments">>],
            <<"contact_email">> => <<"founder@acme.example">>,
            <<"tier_requested">> => <<"free">>},
case stablecoin_hot_submit_erl:submit(Client, Payload) of
    {ok, #{redirect := Redirect, submission_id := Id}} ->
        io:format("~s ~s~n", [Redirect, Id]);
    {error, #{status := Status, code := Code}} ->
        io:format("failed: ~p ~s~n", [Status, Code])
end.
```

`new_client/2` accepts `#{base_url => ..., timeout => Milliseconds}` (defaults:
`https://stablecoin.hot`, `15000`). Errors are maps with `status` (0 for
network/timeout/argument errors), `code`, `issues` and the raw `body`. TLS uses
`verify_peer` against the OS trust store with hostname verification; redirects
are not followed.

## Development

```bash
rebar3 eunit      # local mock-server tests + one live TLS check (expects 401)
rebar3 dialyzer
rebar3 xref
```
