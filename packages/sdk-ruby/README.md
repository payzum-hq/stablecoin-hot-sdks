# stablecoin-hot-submit (Ruby)

Ruby SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) with
an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Gem: https://rubygems.org/gems/stablecoin-hot-submit

## Install

```bash
gem install stablecoin-hot-submit
```

## Usage

```ruby
require 'stablecoin_hot_submit'

client = StablecoinHotSubmit::SubmitClient.new(ENV.fetch('STABLECOIN_HOT_TOKEN'))
result = client.submit(
  name: 'Acme',
  tagline: 'Pay bills with USDC.',
  website: 'https://acme.example',
  categories: ['payments'],
  chains: ['base'],
  stablecoins: ['usdc'],
  country: 'AR',
  geo_focus: ['LATAM'],
  contact_email: 'founder@acme.example',
  tier_requested: 'free'
)
puts "#{result.redirect} #{result.submission_id}"
```

Failures raise `StablecoinHotSubmit::Error` with `status` (0 for network/timeout),
`code`, `issues` and `body`. Requests are never retried.
