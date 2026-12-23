# stablecoin-hot-submit (Lua)

Lua SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) using
an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- LuaRocks: `stablecoin-hot-submit` (https://luarocks.org/search?q=stablecoin-hot-submit)

## Install

```bash
luarocks install stablecoin-hot-submit
```

Depends on `luasocket`, `luasec` (HTTPS with certificate and hostname
verification against the system CA bundle) and `lua-cjson`.

## Usage

```lua
local sdk = require("stablecoin_hot_submit")

local client = assert(sdk.new(os.getenv("STABLECOIN_HOT_TOKEN")))
local result, err = client:submit({
  name = "Acme",
  tagline = "Pay bills with USDC.",
  website = "https://acme.example",
  categories = { "payments" },
  chains = { "base" },
  stablecoins = { "usdc" },
  country = "AR",
  geo_focus = { "LATAM" },
  contact_email = "founder@acme.example",
  tier_requested = "free",
})
if not result then
  error(err.code .. ": " .. err.message)
end
print(result.redirect, result.submission_id)
```

`submit` returns `result` or `nil, err`, where `err` has `status` (0 for
network/timeout), `code`, `message`, `issues` and `body`. Requests are never retried.
