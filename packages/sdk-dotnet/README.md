# StablecoinHot.Submit (.NET)

.NET SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) using an API token.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Token portal: https://stablecoin.hot/developers/

## Install

```bash
dotnet add package StablecoinHot.Submit
```

## Usage

```csharp
using StablecoinHot.Submit;

using var client = new SubmitClient(Environment.GetEnvironmentVariable("STABLECOIN_HOT_TOKEN")!);
var result = await client.SubmitAsync(new SubmissionPayload
{
    Name = "Acme",
    Tagline = "Pay bills with USDC.",
    Website = "https://acme.example",
    Categories = new[] { "payments" },
    Chains = new[] { "base" },
    Stablecoins = new[] { "usdc" },
    Country = "AR",
    GeoFocus = new[] { "LATAM" },
    ContactEmail = "founder@acme.example",
    TierRequested = "free",
});
Console.WriteLine($"{result.Redirect} {result.SubmissionId}");
```
