# stablecoin_hot_submit

Dart / Flutter SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot)
using an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- pub.dev: https://pub.dev/packages/stablecoin_hot_submit

## Install

```bash
dart pub add stablecoin_hot_submit
# Flutter: flutter pub add stablecoin_hot_submit
```

## Usage

```dart
import 'package:stablecoin_hot_submit/stablecoin_hot_submit.dart';

Future<void> main() async {
  final client = SubmitClient(const String.fromEnvironment('STABLECOIN_HOT_TOKEN'));
  final result = await client.submit({
    'name': 'Acme',
    'tagline': 'Pay bills with USDC.',
    'website': 'https://acme.example',
    'categories': ['payments'],
    'chains': ['base'],
    'stablecoins': ['usdc'],
    'country': 'AR',
    'geo_focus': ['LATAM'],
    'contact_email': 'founder@acme.example',
    'tier_requested': 'free',
  });
  print('${result.redirect} ${result.submissionId}');
}
```

Failures throw `StablecoinHotException` with `status` (0 for network/timeout),
`code`, `issues` and `body`. Requests are never retried.
