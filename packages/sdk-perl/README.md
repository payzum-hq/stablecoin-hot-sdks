# Stablecoin::Hot::Submit (Perl)

Perl SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) using
an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- CPAN: https://metacpan.org/pod/Stablecoin::Hot::Submit

## Install

```bash
cpanm Stablecoin::Hot::Submit
```

## Usage

```perl
use Stablecoin::Hot::Submit;

my $client = Stablecoin::Hot::Submit->new($ENV{STABLECOIN_HOT_TOKEN});
my $result = eval { $client->submit({
    name          => 'Acme',
    tagline       => 'Pay bills with USDC.',
    website       => 'https://acme.example',
    categories    => ['payments'],
    chains        => ['base'],
    stablecoins   => ['usdc'],
    country       => 'AR',
    geo_focus     => ['LATAM'],
    contact_email => 'founder@acme.example',
    tier_requested => 'free',
}) };
if (my $err = $@) {
    # Stablecoin::Hot::Submit::Error: status (0 = network), code, issues, body
    die "submit failed: " . $err->code . "\n";
}
print $result->redirect, ' ', $result->submission_id, "\n";
```

HTTPS needs `IO::Socket::SSL` and `Net::SSLeay` (declared as prerequisites);
certificates are always verified. Requests are never retried.
