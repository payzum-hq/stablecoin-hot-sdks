package Stablecoin::Hot::Submit;

use strict;
use warnings;

our $VERSION = '0.1.0';

use HTTP::Tiny;
use JSON::PP ();
use Scalar::Util qw(looks_like_number);

my $DEFAULT_BASE_URL = 'https://stablecoin.hot';
my $USER_AGENT = "stablecoin-hot-submit-perl/$VERSION";

sub _fail {
    my (%args) = @_;
    die Stablecoin::Hot::Submit::Error->new(%args);
}

sub new {
    my ($class, $token, %opts) = @_;
    $token = defined $token && !ref $token ? $token : '';
    $token =~ s/^\s+|\s+$//g;
    _fail(message => 'A stablecoin.hot API token is required.', code => 'missing_token')
        if $token eq '';

    my $timeout = exists $opts{timeout} ? $opts{timeout} : 15;
    _fail(message => 'timeout must be a positive, finite number of seconds.', code => 'invalid_argument')
        unless defined $timeout && looks_like_number($timeout) && $timeout > 0 && $timeout < 9**9**9;

    my $base_url = defined $opts{base_url} ? $opts{base_url} : $DEFAULT_BASE_URL;
    $base_url =~ s{/+$}{};
    _fail(message => 'base_url must be an http(s) URL.', code => 'invalid_argument')
        unless $base_url =~ m{\Ahttps?://[^/]+}i;

    _fail(message => 'transport must be a code reference.', code => 'invalid_argument')
        if defined $opts{transport} && ref($opts{transport}) ne 'CODE';

    return bless {
        token     => $token,
        base_url  => $base_url,
        timeout   => $timeout,
        transport => $opts{transport},
    }, $class;
}

sub submit {
    my ($self, $payload) = @_;
    _fail(message => 'Submission payload must be a hash reference.', code => 'invalid_payload')
        unless ref($payload) eq 'HASH';

    my $body = eval { JSON::PP->new->utf8->canonical->encode($payload) };
    _fail(message => 'Could not encode payload.', code => 'invalid_payload') unless defined $body;

    my $url = $self->{base_url} . '/api/v1/submit';
    my $headers = {
        'Authorization' => 'Bearer ' . $self->{token},
        'Content-Type'  => 'application/json',
        'Accept'        => 'application/json',
        'User-Agent'    => $USER_AGENT,
    };

    my $transport = $self->{transport} || \&_http_tiny_transport;
    my ($status, $raw) = $transport->($url, $headers, $body, $self->{timeout});
    return _parse_response($status, $raw);
}

sub _http_tiny_transport {
    my ($url, $headers, $body, $timeout) = @_;
    my $http = HTTP::Tiny->new(
        timeout      => $timeout,
        agent        => $USER_AGENT,
        verify_SSL   => 1,
        max_redirect => 0,
    );
    my $response = $http->request('POST', $url, { headers => $headers, content => $body });
    # HTTP::Tiny reports transport failures (DNS, refused, TLS, timeout) as a
    # synthetic 599 whose content is the exception text.
    if (($response->{status} || 0) == 599) {
        my $reason = defined $response->{content} ? $response->{content} : 'network error';
        $reason =~ s/\s+\z//;
        _fail(
            message => "Could not reach stablecoin.hot: $reason",
            code    => ($reason =~ /timed out|timeout/i ? 'timeout' : 'network_error'),
        );
    }
    return ($response->{status}, $response->{content});
}

sub _string_field {
    my ($decoded, $key) = @_;
    return undef unless ref($decoded) eq 'HASH';
    my $value = $decoded->{$key};
    return (defined $value && !ref $value && length $value) ? "$value" : undef;
}

sub _parse_response {
    my ($status, $raw) = @_;
    my $decoded;
    if (defined $raw && length $raw) {
        $decoded = eval { JSON::PP->new->utf8->allow_nonref->decode($raw) };
    }

    my $numeric_status = (defined $status && looks_like_number($status)) ? int($status) : 0;
    if ($numeric_status < 200 || $numeric_status >= 300) {
        my $code = _string_field($decoded, 'error') // "http_$numeric_status";
        my $issues = ref($decoded) eq 'HASH' && ref($decoded->{issues}) eq 'ARRAY' ? $decoded->{issues} : [];
        _fail(
            message => "Submission failed: $code",
            status  => $numeric_status,
            code    => $code,
            issues  => $issues,
            body    => $decoded,
        );
    }

    my $redirect = _string_field($decoded, 'redirect');
    _fail(
        message => 'Unexpected response from the submit API.',
        status  => $numeric_status,
        code    => 'invalid_response',
        body    => $decoded,
    ) unless defined $redirect;

    return Stablecoin::Hot::Submit::Result->new(
        redirect      => $redirect,
        submission_id => _string_field($decoded, 'submission_id') // '',
    );
}

package Stablecoin::Hot::Submit::Result;

sub new {
    my ($class, %args) = @_;
    return bless {%args}, $class;
}

sub redirect      { $_[0]->{redirect} }
sub submission_id { $_[0]->{submission_id} }

package Stablecoin::Hot::Submit::Error;

use overload '""' => sub { $_[0]->{message} }, fallback => 1;

sub new {
    my ($class, %args) = @_;
    return bless {
        message => $args{message} // 'request failed',
        status  => $args{status} // 0,
        code    => $args{code} // 'request_failed',
        issues  => $args{issues} // [],
        body    => $args{body},
    }, $class;
}

sub message { $_[0]->{message} }
sub status  { $_[0]->{status} }
sub code    { $_[0]->{code} }
sub issues  { $_[0]->{issues} }
sub body    { $_[0]->{body} }

1;
__END__

=head1 NAME

Stablecoin::Hot::Submit - Submit listings to the stablecoin.hot directory

=head1 SYNOPSIS

    use Stablecoin::Hot::Submit;

    my $client = Stablecoin::Hot::Submit->new($ENV{STABLECOIN_HOT_TOKEN});
    my $result = eval {
        $client->submit({
            name          => 'Acme',
            tagline       => 'Pay bills with USDC.',
            website       => 'https://acme.example',
            categories    => ['payments'],
            contact_email => 'founder@acme.example',
        });
    };
    if (my $err = $@) {
        die "submit failed: " . $err->code . "\n";
    }
    print $result->redirect, ' ', $result->submission_id, "\n";

=head1 DESCRIPTION

Client for C<POST https://stablecoin.hot/api/v1/submit> using an API token
created at L<https://stablecoin.hot/developers/>. Requests are never retried.

HTTPS requires L<IO::Socket::SSL> (1.968+) and L<Net::SSLeay>; certificates
are always verified.

=head1 METHODS

=head2 new($token, %options)

Options: C<base_url> (default C<https://stablecoin.hot>), C<timeout> in
seconds (default 15) and C<transport>, a code reference used in tests that
receives C<($url, \%headers, $body, $timeout)> and returns C<($status, $content)>.

=head2 submit(\%payload)

Returns a C<Stablecoin::Hot::Submit::Result> with C<redirect> and
C<submission_id>. Dies with a C<Stablecoin::Hot::Submit::Error> exposing
C<message>, C<status> (0 for network errors), C<code> (for example
C<rate_limited> or C<invalid_payload>), C<issues> and C<body>.

=head1 LICENSE

MIT

=cut
