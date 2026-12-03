#!/usr/bin/perl
################################################################################
#
# build_site.pl - rebuild transitionelement.com on the live server
#
# Run this BY HAND on the server. It is not a web script and refuses to run as one.
#
#   cd /home/transitionelement/src/transitionelement
#   perl bin/build_site.pl            # git pull, then jekyll build into /home/transitionelement/html/
#   perl bin/build_site.pl --no-pull  # build without "git pull"
#
# Replaces the old web-callable build script (it ran "git pull" and a Jekyll build for
# anyone who requested its URL). Stops on the first failure; exit code 0 means success.
#
################################################################################
use strict;
use warnings;
use Fcntl qw(:flock);

if ($ENV{'GATEWAY_INTERFACE'} || $ENV{'REQUEST_METHOD'}) {
    print "Content-type: text/plain\n\nThis script is run from the command line only.\n";
    exit 1;
}

my $REPO = $ENV{'SITE_REPO'} || '/home/transitionelement/src/transitionelement';
my $DEST = $ENV{'SITE_WWW'}  || '/home/transitionelement/html/';

my %opt = (pull => 1);
foreach my $arg (@ARGV) {
    if    ($arg eq '--no-pull') { $opt{pull} = 0 }
    elsif ($arg eq '--help' || $arg eq '-h') { usage(0) }
    else  { print "Unknown option: $arg\n"; usage(1) }
}

open(my $lock, '>', "/tmp/build_site.pl.lock") or die "Cannot open lock file: $!\n";
flock($lock, LOCK_EX | LOCK_NB) or die "Another build is already running.\n";

chdir $REPO or die "Cannot go to $REPO: $!\n";
delete $ENV{'GIT_INDEX_FILE'};
delete $ENV{'GIT_DIR'};
$ENV{'JEKYLL_ENV'} = 'production';
my $start = time;

if ($opt{pull}) {
    step("Pulling the latest changes");
    run('git', 'pull', '--ff-only');
}

step("Building the site with Jekyll into $DEST");
run('bundle', 'exec', 'jekyll', 'build', '--source', $REPO, '--destination', $DEST);

print "\nDone in " . (time - $start) . "s.\n";
exit 0;

sub step { print "\n==> $_[0]\n" }

sub run {
    my @cmd = @_;
    print "    \$ @cmd\n";
    my $rc = system(@cmd);
    if ($rc != 0) {
        my $why = $rc == -1 ? "could not start: $!" : "exit code " . ($rc >> 8);
        die "\nSTOPPED: '$cmd[0]' failed ($why). Nothing after this step was run.\n";
    }
}

sub usage {
    print "Usage: perl bin/build_site.pl [--no-pull]\n";
    exit $_[0];
}
