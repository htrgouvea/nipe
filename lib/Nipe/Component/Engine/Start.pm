package Nipe::Component::Engine::Start {
	use strict;
	use warnings;
	use FindBin;
	use Readonly;
	use Nipe::Component::Utils::Device;
	use Nipe::Component::Utils::Status;

	our $VERSION = '0.0.8';

	Readonly my $STATUS_ATTEMPTS => 45;

	sub new {
		my %device        = Nipe::Component::Utils::Device -> new();
		my $dns_port      = '9061';
		my $transfer_port = '9051';
		my @table         = qw(nat filter);
		my $network       = '10.66.0.0/255.255.0.0';
		my $torrc         = "$FindBin::RealBin/.configs/$device{distribution}-torrc";

		_run_command(q{pkill -f '[.]configs/.*-torrc' 2>/dev/null});

		_run_command('mkdir -p /run/nipe');

		if (! -e '/run/nipe/iptables.rules') {
			_run_command('iptables-save > /run/nipe/iptables.rules');
			_run_command('ip6tables-save > /run/nipe/ip6tables.rules 2>/dev/null');
		}

		_run_command('mkdir -p /run/tor /var/log/tor /var/lib/tor');
		_run_command("chown $device{username}:$device{username} /run/tor /var/log/tor /var/lib/tor");
		_run_command('chmod 700 /run/tor');

		foreach my $table (@table) {
			my $target = 'ACCEPT';

			if ($table eq 'nat') {
				$target = 'RETURN';
			}

			_run_command("iptables -t $table -F OUTPUT");
			_run_command("iptables -t $table -A OUTPUT -m state --state ESTABLISHED -j $target");
			_run_command("iptables -t $table -A OUTPUT -m owner --uid $device{username} -j $target");

			my $match_dns_port = $dns_port;

			if ($table eq 'nat') {
				$target         = "REDIRECT --to-ports $dns_port";
				$match_dns_port = '53';
			}

			_run_command("iptables -t $table -A OUTPUT -p udp --dport $match_dns_port -j $target");
			_run_command("iptables -t $table -A OUTPUT -p tcp --dport $match_dns_port -j $target");

			if ($table eq 'nat') {
				$target = "REDIRECT --to-ports $transfer_port";
			}

			_run_command("iptables -t $table -A OUTPUT -d $network -p tcp -j $target");

			if ($table eq 'nat') {
				$target = 'RETURN';
			}

			_run_command("iptables -t $table -A OUTPUT -d 127.0.0.1/8    -j $target");
			_run_command("iptables -t $table -A OUTPUT -d 192.168.0.0/16 -j $target");
			_run_command("iptables -t $table -A OUTPUT -d 172.16.0.0/12  -j $target");
			_run_command("iptables -t $table -A OUTPUT -d 10.0.0.0/8     -j $target");

			if ($table eq 'nat') {
				$target = "REDIRECT --to-ports $transfer_port";
			}

			_run_command("iptables -t $table -A OUTPUT -p tcp -j $target");
		}

		_run_command('iptables -t filter -A OUTPUT -j REJECT');

		if (-d '/proc/sys/net/ipv6') {
			_run_command('ip6tables -t nat -F OUTPUT');
			_run_command('ip6tables -t filter -F OUTPUT');
			_run_command('ip6tables -t filter -A OUTPUT -o lo -j ACCEPT');
			_run_command('ip6tables -t filter -A OUTPUT -j REJECT');
		}

		_run_command('conntrack -F > /dev/null 2>&1');

		_run_command("tor -f $torrc > /dev/null");

		my $status;

		foreach (1 .. $STATUS_ATTEMPTS) {
			$status = Nipe::Component::Utils::Status -> new();

			if ($status =~ /true/sm) {
				return 1;
			}

			_pause();
		}

		return $status;
	}

	sub _run_command {
		my ($command) = @_;

		return system $command;
	}

	sub _pause {
		return sleep 1;
	}
}

1;
