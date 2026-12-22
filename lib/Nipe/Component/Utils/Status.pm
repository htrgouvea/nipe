package Nipe::Component::Utils::Status {
	use JSON;
	use strict;
	use warnings;
	use English '-no_match_vars';
	use Readonly;

	Readonly my $TIMEOUT => 60;

	our $VERSION = '0.0.6';

	sub new {
		my $api_check = 'https://check.torproject.org/api/ip';
		my $content   = _fetch($api_check);

		if (defined $content) {
			my $data = decode_json($content);

			my $check_ip  = $data -> {'IP'};
			my $check_tor = $data -> {'IsTor'} ? 'true' : 'false';

			return "\n\r[+] Status: $check_tor \n\r[+] Ip: $check_ip\n\n";
		}

		return "\n[!] ERROR: sorry, it was not possible to establish a connection to the server.\n\n";
	}

	sub _fetch {
		my ($url) = @_;

		open my $curl, '-|', 'curl', '-q', '--silent', '--fail', '--location',
			'--proto', '=https', '--proto-redir', '=https', '--max-time', $TIMEOUT, $url or return;

		my $content = do { local $INPUT_RECORD_SEPARATOR = undef; <$curl> };

		close $curl or return;

		return $content;
	}
}

1;
