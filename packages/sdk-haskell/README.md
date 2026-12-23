# stablecoin-hot-submit (Haskell)

Haskell SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot)
using an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Hackage: https://hackage.haskell.org/package/stablecoin-hot-submit

## Install

```bash
cabal install --lib stablecoin-hot-submit http-client-tls
```

## Usage

```haskell
{-# LANGUAGE OverloadedStrings #-}
import Data.Aeson (object, (.=))
import Network.HTTP.Client (newManager)
import Network.HTTP.Client.TLS (tlsManagerSettings)
import StablecoinHotSubmit

main :: IO ()
main = do
  manager <- newManager tlsManagerSettings
  case newClient "STABLECOIN_HOT_TOKEN" manager of
    Left err -> putStrLn ("invalid client: " ++ errorBody err)
    Right client -> do
      result <- submit client $ object
        [ "name" .= ("Acme" :: String)
        , "tagline" .= ("Pay bills with USDC." :: String)
        , "website" .= ("https://acme.example" :: String)
        , "categories" .= (["payments"] :: [String])
        , "contact_email" .= ("founder@acme.example" :: String)
        , "tier_requested" .= ("free" :: String)
        ]
      case result of
        Right ok -> print (redirect ok, submissionId ok)
        Left err -> putStrLn ("failed: " ++ errorCode err)
```

`newClientWith token baseUrl timeoutMicros manager` overrides the defaults
(`https://stablecoin.hot`, 15 s). `submit` returns `Left StablecoinHotError`
for API, network and timeout failures (`errorStatus` is `0` for the last two);
it never throws for them. Use `tlsManagerSettings` for certificate-verified
HTTPS. Redirects are not followed.

## Development

```bash
cabal build all --enable-tests --ghc-options=-Werror
cabal test   # mock-server tests + one live TLS check (expects 401)
cabal check
```
