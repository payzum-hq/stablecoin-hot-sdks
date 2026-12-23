# stablecoin-hot/submit-sdk (PHP)

PHP SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) using
an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot

## Install

```bash
composer require stablecoin-hot/submit-sdk
```

## Usage

```php
<?php
require 'vendor/autoload.php';

use StablecoinHot\Submit\SubmitClient;

$client = new SubmitClient(getenv('STABLECOIN_HOT_TOKEN'));
$result = $client->submit([
    'name' => 'Acme',
    'tagline' => 'Pay bills with USDC.',
    'website' => 'https://acme.example',
    'categories' => ['payments'],
    'chains' => ['base'],
    'stablecoins' => ['usdc'],
    'country' => 'AR',
    'geo_focus' => ['LATAM'],
    'contact_email' => 'founder@acme.example',
    'tier_requested' => 'free',
]);
echo $result->redirect . ' ' . $result->submissionId;
```
