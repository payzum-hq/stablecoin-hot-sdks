# stablecoin-hot-submit

Submit stablecoin businesses and products to the [stablecoin.hot](https://stablecoin.hot)
directory using an API token. No browser, no Turnstile.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Token portal: https://stablecoin.hot/developers/

## Install

```bash
pip install stablecoin-hot-submit
```

## Usage

Sign in with Google at https://stablecoin.hot/developers/ to generate a token:

```python
import os
from stablecoin_hot_submit import SubmitClient

client = SubmitClient(os.environ["STABLECOIN_HOT_TOKEN"])
result = client.submit({
    "name": "Acme",
    "tagline": "Pay bills with USDC.",
    "website": "https://acme.example",
    "categories": ["payments"],
    "chains": ["base"],
    "stablecoins": ["usdc"],
    "country": "AR",
    "geo_focus": ["LATAM"],
    "contact_email": "founder@acme.example",
    "tier_requested": "free",
})
print(result.redirect, result.submission_id)
```

The SDK sends `POST https://stablecoin.hot/api/v1/submit` with
`Authorization: Bearer <token>`. Requests are rate-limited per token, per
developer per day and per IP.
