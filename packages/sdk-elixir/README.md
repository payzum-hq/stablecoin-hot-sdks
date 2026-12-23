# stablecoin_hot_submit (Elixir)

Elixir SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot)
using an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Hex: https://hex.pm/packages/stablecoin_hot_submit

## Install

```elixir
def deps do
  [{:stablecoin_hot_submit, "~> 0.1.0"}]
end
```

## Usage

```elixir
client = StablecoinHotSubmit.Client.new(System.fetch_env!("STABLECOIN_HOT_TOKEN"))

case StablecoinHotSubmit.Client.submit(client, %{
  name: "Acme",
  tagline: "Pay bills with USDC.",
  website: "https://acme.example",
  categories: ["payments"],
  chains: ["base"],
  stablecoins: ["usdc"],
  country: "AR",
  geo_focus: ["LATAM"],
  contact_email: "founder@acme.example",
  tier_requested: "free"
}) do
  {:ok, result} -> IO.puts("#{result.redirect} #{result.submission_id}")
  {:error, error} -> IO.puts("failed: #{error.code}")
end
```

`error` is a `%StablecoinHotSubmit.Error{}` with `status` (0 for network/timeout),
`code`, `issues` and `body`. Requires Erlang/OTP 25+ (TLS peer and hostname
verification use the OS trust store). Requests are never retried.
