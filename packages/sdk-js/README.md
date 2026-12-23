# stablecoin-hot-submit

Submit stablecoin businesses and products to the [stablecoin.hot](https://stablecoin.hot) directory with an API token. No browser, no Turnstile.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Token portal: https://stablecoin.hot/developers/

## Install

```bash
npm install stablecoin-hot-submit
# or JSR: jsr add @stablecoin-hot/submit
```

Sign in with Google at https://stablecoin.hot/developers/ to generate a token.

## Usage

```js
import { SubmitClient } from 'stablecoin-hot-submit'

const client = new SubmitClient(process.env.STABLECOIN_HOT_TOKEN)

const result = await client.submit({
  name: 'Acme',
  tagline: 'Pay bills with USDC.',
  website: 'https://acme.example',
  categories: ['payments'],
  chains: ['base'],
  stablecoins: ['usdc'],
  country: 'AR',
  geo_focus: ['LATAM'],
  contact_email: 'founder@acme.example',
  tier_requested: 'free',
})

console.log(result.redirect, result.submissionId)
```

The endpoint is `POST https://stablecoin.hot/api/v1/submit` with `Authorization: Bearer <token>`.
Tokens are rate-limited per token, per developer per day and per IP.
