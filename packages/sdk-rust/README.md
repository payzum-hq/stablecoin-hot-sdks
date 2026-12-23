# stablecoin-hot-submit (Rust)

Rust SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) with
an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot

## Install

```bash
cargo add stablecoin-hot-submit
```

## Usage

```rust
use stablecoin_hot_submit::{SubmissionPayload, SubmitClient};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let client = SubmitClient::new(std::env::var("STABLECOIN_HOT_TOKEN")?)?;
    let result = client.submit(&SubmissionPayload::new(
        "Acme",
        "Pay bills with USDC.",
        "https://acme.example",
        ["payments"],
        "founder@acme.example",
    ))?;
    println!("{} {}", result.redirect, result.submission_id);
    Ok(())
}
```
