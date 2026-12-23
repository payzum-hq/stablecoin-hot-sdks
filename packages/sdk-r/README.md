# stablecoinhot (R)

R SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) using an
API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- CRAN: https://cran.r-project.org/package=stablecoinhot

## Install

```r
remotes::install_git("https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot.git",
                     subdir = "packages/sdk-r")
# after CRAN publication: install.packages("stablecoinhot")
```

## Usage

```r
library(stablecoinhot)

client <- submit_client(Sys.getenv("STABLECOIN_HOT_TOKEN"))
result <- submit_listing(client, list(
  name = "Acme",
  tagline = "Pay bills with USDC.",
  website = "https://acme.example",
  categories = list("payments"),
  chains = list("base"),
  stablecoins = list("usdc"),
  country = "AR",
  geo_focus = list("LATAM"),
  contact_email = "founder@acme.example",
  tier_requested = "free"
))
print(result$redirect)
```

Failures signal a `stablecoin_hot_error` condition with `status` (0 for
network/timeout), `code`, `issues` and `body`:

```r
tryCatch(submit_listing(client, payload), stablecoin_hot_error = function(e) message(e$code))
```
