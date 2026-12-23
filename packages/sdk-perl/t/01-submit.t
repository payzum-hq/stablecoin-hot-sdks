use strict;
use warnings;
use Test::More;

use lib 'lib';
use Stablecoin::Hot::Submit;

sub stub {
    my ($status, $body) = @_;
    return sub { return ($status, $body) };
}

sub error_of {
    my ($code) = @_;
    local $@;
    eval { $code->(); 1 } and return undef;
    return $@;
}

my $seen;
my $client = Stablecoin::Hot::Submit->new('sh_dir_test', transport => sub {
    my ($url, $headers, $body, $timeout) = @_;
    $seen = { url => $url, headers => $headers, body => $body, timeout => $timeout };
    return (200, '{"redirect":"/directory/submit/thanks/","submission_id":"sub_1"}');
});

my $result = $client->submit({
    name => 'Acme', tagline => 'Pay bills with USDC.', website => 'https://acme.test',
    categories => ['payments'], contact_email => 'a@acme.test',
});
is($result->redirect, '/directory/submit/thanks/', 'redirect parsed');
is($result->submission_id, 'sub_1', 'submission id parsed');
is($result->{redirect}, '/directory/submit/thanks/', 'hash access still works');
is($seen->{url}, 'https://stablecoin.hot/api/v1/submit', 'endpoint url');
is($seen->{headers}{'Authorization'}, 'Bearer sh_dir_test', 'bearer token');
is($seen->{timeout}, 15, 'default timeout');
like($seen->{body}, qr/"name":"Acme"/, 'payload serialized');

my $limited = Stablecoin::Hot::Submit->new('sh_dir_test', transport => stub(429, '{"error":"rate_limited"}'));
my $err = error_of(sub { $limited->submit({ name => 'Acme' }) });
isa_ok($err, 'Stablecoin::Hot::Submit::Error');
is($err->status, 429, 'status mapped');
is($err->code, 'rate_limited', 'error code mapped');
is("$err", 'Submission failed: rate_limited', 'stringifies to message');

my $invalid = Stablecoin::Hot::Submit->new('t',
    transport => stub(400, '{"error":"invalid_payload","issues":[{"path":["website"]}]}'));
$err = error_of(sub { $invalid->submit({ name => 'Acme' }) });
is($err->code, 'invalid_payload', 'validation code');
is(scalar @{ $err->issues }, 1, 'validation issues exposed');

$err = error_of(sub { Stablecoin::Hot::Submit->new('t', transport => stub(200, '<html>'))->submit({ name => 'A' }) });
is($err->code, 'invalid_response', 'non-JSON success rejected');
$err = error_of(sub { Stablecoin::Hot::Submit->new('t', transport => stub(200, '"str"'))->submit({ name => 'A' }) });
is($err->code, 'invalid_response', 'non-object JSON rejected');
$err = error_of(sub { Stablecoin::Hot::Submit->new('t', transport => stub(502, ''))->submit({ name => 'A' }) });
is($err->code, 'http_502', 'empty error body mapped to http status');

is(error_of(sub { Stablecoin::Hot::Submit->new('   ') })->code, 'missing_token', 'missing token');
is(error_of(sub { Stablecoin::Hot::Submit->new('t', timeout => 0) })->code, 'invalid_argument', 'zero timeout');
is(error_of(sub { Stablecoin::Hot::Submit->new('t', timeout => 'abc') })->code, 'invalid_argument', 'non-numeric timeout');
is(error_of(sub { Stablecoin::Hot::Submit->new('t', base_url => 'ftp://x') })->code, 'invalid_argument', 'bad base_url');
is(error_of(sub { $client->submit([]) })->code, 'invalid_payload', 'non-hash payload');

my $offline = Stablecoin::Hot::Submit->new('t', base_url => 'http://127.0.0.1:1', timeout => 2);
$err = error_of(sub { $offline->submit({ name => 'A' }) });
is($err->status, 0, 'network error status 0 (real HTTP::Tiny transport)');
is($err->code, 'network_error', 'network error code');

done_testing();
