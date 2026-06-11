package Nipe::Component::Engine::Stop {
	use strict;
	use warnings;
	use Nipe::Component::Utils::Device;

	our $VERSION = '0.0.5';

	our $TOR_INIT_SCRIPT = '/etc/init.d/tor';
	our $IPV6_PROC_PATH  = '/proc/sys/net/ipv6';

	sub new {
		my %device   = Nipe::Component::Utils::Device -> new();
		my @table    = qw(nat filter);
		my $stop_tor = 'systemctl stop tor';

		if ($device{distribution} eq 'void') {
			$stop_tor = 'sv stop tor > /dev/null';
		}

		if (-e $TOR_INIT_SCRIPT) {
			$stop_tor = '/etc/init.d/tor stop > /dev/null';
		}

		system q{pkill -f '[.]configs/.*-torrc' 2>/dev/null};

		foreach my $table (@table) {
			system "iptables -t $table -F OUTPUT";

			if (-d $IPV6_PROC_PATH) {
				system "ip6tables -t $table -F OUTPUT";
			}
		}

		if (-s '/run/nipe/iptables.rules') {
			system 'iptables-restore < /run/nipe/iptables.rules';
		}

		if (-d $IPV6_PROC_PATH && -s '/run/nipe/ip6tables.rules') {
			system 'ip6tables-restore < /run/nipe/ip6tables.rules';
		}

		system 'rm -rf /run/nipe';
		system $stop_tor;

		return 1;
	}
}

1;
