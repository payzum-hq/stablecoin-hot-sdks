# stablecoin-hot-submit (Go)

Go SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) with
an API token. No browser or Turnstile required.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Token portal: https://stablecoin.hot/developers/

## Install

```bash
go get github.com/payzum-hq/stablecoin-hot-sdks/packages/sdk-go
```

## Usage

```go
package main

import (
	"context"
	"fmt"
	"os"

	stablecoinhot "github.com/payzum-hq/stablecoin-hot-sdks/packages/sdk-go"
)

func main() {
	client, err := stablecoinhot.NewClient(os.Getenv("STABLECOIN_HOT_TOKEN"))
	if err != nil {
		panic(err)
	}
	res, err := client.Submit(context.Background(), stablecoinhot.SubmissionPayload{
		Name:         "Acme",
		Tagline:      "Pay bills with USDC.",
		Website:      "https://acme.example",
		Categories:   []string{"payments"},
		Chains:       []string{"base"},
		Stablecoins:  []string{"usdc"},
		Country:      stablecoinhot.String("AR"),
		GeoFocus:     []string{"LATAM"},
		ContactEmail: "founder@acme.example",
	})
	if err != nil {
		panic(err)
	}
	fmt.Println(res.Redirect, res.SubmissionID)
}
```

The client calls `POST https://stablecoin.hot/api/v1/submit` with
`Authorization: Bearer <token>`.
