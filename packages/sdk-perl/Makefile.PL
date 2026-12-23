use strict;
use warnings;
use ExtUtils::MakeMaker;

WriteMakefile(
    NAME          => 'Stablecoin::Hot::Submit',
    VERSION_FROM  => 'lib/Stablecoin/Hot/Submit.pm',
    ABSTRACT      => 'Submit listings to the stablecoin.hot directory using an API token',
    AUTHOR        => 'stablecoin.hot <support@stablecoin.hot>',
    LICENSE       => 'mit',
    MIN_PERL_VERSION => '5.030',
    PREREQ_PM     => {
        'HTTP::Tiny'      => '0.076',
        'IO::Socket::SSL' => '1.968',
        'JSON::PP'        => '4.00',
        'Net::SSLeay'     => '1.49',
        'Scalar::Util'    => '0',
    },
    TEST_REQUIRES => {
        'Test::More' => '0.98',
    },
    META_MERGE    => {
        'meta-spec' => { version => 2 },
        resources => {
            homepage   => 'https://stablecoin.hot',
            repository => {
                type => 'git',
                url  => 'https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot.git',
                web  => 'https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot',
            },
            bugtracker => {
                web => 'https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot/-/issues',
            },
        },
    },
);
