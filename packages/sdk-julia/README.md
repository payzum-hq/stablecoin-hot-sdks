# StablecoinHotSubmit.jl

Julia SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) using
an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Julia General Registry: https://juliahub.com/ui/Packages/General/StablecoinHotSubmit

## Install

```julia
using Pkg
Pkg.add(url = "https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot.git", subdir = "packages/sdk-julia")
# after registry publication: Pkg.add("StablecoinHotSubmit")
```

## Usage

```julia
using StablecoinHotSubmit

client = new_client(ENV["STABLECOIN_HOT_TOKEN"])
result = submit(client, Dict(
    "name" => "Acme",
    "tagline" => "Pay bills with USDC.",
    "website" => "https://acme.example",
    "categories" => ["payments"],
    "chains" => ["base"],
    "stablecoins" => ["usdc"],
    "country" => "AR",
    "geo_focus" => ["LATAM"],
    "contact_email" => "founder@acme.example",
    "tier_requested" => "free",
))
println(result.redirect, " ", result.submission_id)
```

Failures throw `StablecoinHotError` with `status` (0 for network/timeout),
`code`, `issues` and `body`. Requests are never retried.
