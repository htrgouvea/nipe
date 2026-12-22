package main;

our $VERSION = '0.001';

use strict;
use warnings;

use Test::More;
use Test::MockModule;
use File::Temp qw(tempdir);

use lib 'lib';
use_ok('Nipe::Component::Utils::Status');

my %mock_response;
my $requested_url;

my $status_mock = Test::MockModule->new('Nipe::Component::Utils::Status');
$status_mock->mock(
	'_fetch',
	sub {
		my ($url) = @_;
		$requested_url = $url;

		if ($mock_response{status} == 200) {
			return $mock_response{content};
		}

		return;
	}
);

subtest 'returns tor-enabled status when the API reports Tor' => sub {
	plan tests => 2;

	%mock_response = (
		status  => 200,
		content => '{"IP":"203.0.113.10","IsTor":true}',
	);
	$requested_url = undef;

	my $result = Nipe::Component::Utils::Status->new();

	is($requested_url, 'https://check.torproject.org/api/ip', 'requests the Tor status API');
	is($result, "\n\r[+] Status: true \n\r[+] Ip: 203.0.113.10\n\n", 'returns the expected success payload');
};

subtest 'returns tor-disabled status when the API reports a non-Tor IP' => sub {
	plan tests => 1;

	%mock_response = (
		status  => 200,
		content => '{"IP":"198.51.100.7","IsTor":false}',
	);

	my $result = Nipe::Component::Utils::Status->new();

	is($result, "\n\r[+] Status: false \n\r[+] Ip: 198.51.100.7\n\n", 'marks the status as false');
};

subtest 'returns an error message when the API request fails' => sub {
	plan tests => 1;

	%mock_response = (
		status  => 500,
		content => q{},
	);

	my $result = Nipe::Component::Utils::Status->new();

	is(
		$result,
		"\n[!] ERROR: sorry, it was not possible to establish a connection to the server.\n\n",
		'returns the connection error message'
	);
};

$status_mock->unmock_all();

my $bin = tempdir(CLEANUP => 1);

open my $stub, '>', "$bin/curl" or die "cannot write the curl stub: $!\n";
print {$stub} <<'STUB';
#!/bin/sh
printf '%s\n' "$@" > "$STUB_ARGS"
if [ -n "$STUB_FAIL" ]; then exit 22; fi
printf '%s' "$STUB_BODY"
STUB
close $stub or die "cannot write the curl stub: $!\n";
chmod 0755, "$bin/curl" or die "cannot make the curl stub executable: $!\n";

local $ENV{PATH}      = "$bin:$ENV{PATH}";
local $ENV{STUB_ARGS} = "$bin/args";
local $ENV{STUB_BODY} = '{"IP":"203.0.113.10","IsTor":true}';

subtest 'fetches the API with curl over https only' => sub {
	plan tests => 5;

	local $ENV{STUB_FAIL} = q{};

	my $content = Nipe::Component::Utils::Status::_fetch('https://check.torproject.org/api/ip');

	open my $fh, '<', "$bin/args" or die "cannot read the curl arguments: $!\n";
	chomp(my @arguments = <$fh>);
	close $fh or die "cannot read the curl arguments: $!\n";

	my %follows = map { $arguments[$_] => $arguments[$_ + 1] } 0 .. $#arguments - 1;

	is($content, $ENV{STUB_BODY}, 'returns what curl printed');
	is($arguments[0], '-q', 'ignores any .curlrc so certificate checks stay on');
	ok(scalar(grep { $_ eq '--fail' } @arguments), 'treats HTTP errors as failures');
	is($follows{'--proto'}, '=https', 'refuses anything but https');
	is($arguments[-1], 'https://check.torproject.org/api/ip', 'requests the given URL');
};

subtest 'returns nothing when curl fails' => sub {
	plan tests => 1;

	local $ENV{STUB_FAIL} = 1;

	is(Nipe::Component::Utils::Status::_fetch('https://check.torproject.org/api/ip'), undef, 'reports the failure');
};

done_testing();

1;
