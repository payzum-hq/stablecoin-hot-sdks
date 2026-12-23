# StablecoinHotSubmit (PowerShell)

PowerShell SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot)
using an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- PowerShell Gallery: https://www.powershellgallery.com/packages/StablecoinHotSubmit

## Install

```powershell
Install-Module StablecoinHotSubmit -Scope CurrentUser
```

## Usage

```powershell
Import-Module StablecoinHotSubmit

$client = New-StablecoinHotClient -Token $env:STABLECOIN_HOT_TOKEN
$result = Submit-StablecoinHotListing -Client $client -Payload @{
    name          = 'Acme'
    tagline       = 'Pay bills with USDC.'
    website       = 'https://acme.example'
    categories    = @('payments')
    chains        = @('base')
    stablecoins   = @('usdc')
    country       = 'AR'
    geo_focus     = @('LATAM')
    contact_email = 'founder@acme.example'
    tier_requested = 'free'
}
Write-Output "$($result.Redirect) $($result.SubmissionId)"
```

Failures throw `StablecoinHotException` with `Status` (0 for network/timeout),
`Code` (`invalid_token`, `rate_limited`, `invalid_payload`, `timeout`,
`network_error`, ...), `Issues` and `RawBody`. Requests are never retried.

```powershell
try { Submit-StablecoinHotListing -Client $client -Payload $payload }
catch { if ($_.Exception.Code -eq 'rate_limited') { Write-Warning 'Slow down.' } else { throw } }
```

Requires PowerShell 7.0+.

## Test

```powershell
pwsh -File tests/Test-Client.ps1
```
