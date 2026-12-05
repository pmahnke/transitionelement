#!/usr/bin/perl
################################################################################
#
# missing_excerpts.pl - list posts that have no excerpt
#
#   perl bin/missing_excerpts.pl                 # one path per line
#   perl bin/missing_excerpts.pl --count         # just the number
#   perl bin/missing_excerpts.pl --by-year       # how many per year
#   perl bin/missing_excerpts.pl --year 2008     # only that year
#   perl bin/missing_excerpts.pl --suggest       # also show a suggested excerpt
#
# A post counts as missing an excerpt when it has no "excerpt:" line, or the line
# is there but empty. (The site shows a description made from the start of the post
# in either case, so an excerpt is only needed where that reads badly.)
#
# Read-only: it never changes a post.
#
################################################################################
use strict;
use warnings;
use utf8;
use File::Find ();
use FindBin qw($Bin);

binmode STDOUT, ':encoding(UTF-8)';

my %opt = (repo => "$Bin/..");
my @args = @ARGV;
while (@args) {
    my $a = shift @args;
    if    ($a eq '--repo')    { $opt{repo} = shift @args }
    elsif ($a eq '--year')    { $opt{year} = shift @args }
    elsif ($a eq '--count')   { $opt{count} = 1 }
    elsif ($a eq '--by-year') { $opt{by_year} = 1 }
    elsif ($a eq '--suggest') { $opt{suggest} = 1 }
    elsif ($a eq '-h' || $a eq '--help') { usage(0) }
    else  { print STDERR "Unknown option: $a\n"; usage(1) }
}
my $posts = "$opt{repo}/_posts";
die "No _posts folder at $posts\n" unless -d $posts;

my @files;
File::Find::find({ no_chdir => 1, wanted => sub {
    push @files, $File::Find::name if -f $_ && /\.(?:md|markdown|html|textile)\z/i;
} }, $posts);

my (@missing, %by_year);
for my $path (sort @files) {
    my ($year) = $path =~ m{/_posts/(\d{4})/};
    next if defined $opt{year} && (!defined $year || $year ne $opt{year});
    open(my $fh, '<:encoding(UTF-8)', $path) or do { warn "Cannot read $path: $!\n"; next };
    local $/; my $text = <$fh>; close $fh;
    my ($fm, $body) = $text =~ /\A---\s*\n(.*?)\n---[ \t]*\n?(.*)\z/s or next;
    next unless excerpt_missing($fm);
    push @missing, [ $path, $body ];
    $by_year{ $year // '?' }++;
}

if ($opt{count}) { print scalar(@missing), "\n"; exit 0 }
if ($opt{by_year}) {
    printf "%s  %d\n", $_, $by_year{$_} for sort keys %by_year;
    printf "total %d\n", scalar @missing;
    exit 0;
}
for my $m (@missing) {
    (my $rel = $m->[0]) =~ s{^\Q$opt{repo}\E/}{};
    print "$rel\n";
    print '    ', suggestion($m->[1]), "\n" if $opt{suggest};
}
exit 0;

################################################################################

# true when there is no excerpt line, or it is empty (also "excerpt: |" with nothing under it)
sub excerpt_missing {
    my ($fm) = @_;
    return 1 unless $fm =~ /^excerpt:/m;
    return 0 if $fm =~ /^excerpt:[ \t]*(?![|>][-+]?[ \t]*$)[^\s"'|>]/m;       # excerpt: some words
    return 0 if $fm =~ /^excerpt:[ \t]*["'][^"']+["']/m;                       # excerpt: "some words"
    return 1 unless $fm =~ /^excerpt:[ \t]*[|>]?[-+]?[ \t]*\n((?:[ \t]+.*\n?)*)/m;
    my $block = $1;
    return $block =~ /\S/ ? 0 : 1;
}

# the start of the post as plain text, cut at a word (about 160 characters)
sub suggestion {
    my ($body) = @_;
    $body =~ s/\{%.*?%\}//gs;
    $body =~ s/\{\{.*?\}\}//gs;
    my $para = '';
    for my $p (split /\n\s*\n/, $body) {
        my $t = $p;
        $t =~ s/<[^>]*>//g;                       # HTML
        $t =~ s/!\[[^\]]*\]\([^)]*\)//g;          # images
        $t =~ s/\[([^\]]*)\]\([^)]*\)/$1/g;       # [text](url) -> text
        $t =~ s/^\s*[>#*-]+\s*//mg;               # quotes, headings, bullets
        $t =~ s/[*_`]+//g;
        $t =~ s/\s+/ /g;
        $t =~ s/^ | $//g;
        if (length $t > 20) { $para = $t; last }
    }
    return '(no text found)' unless length $para;
    return $para if length $para <= 160;
    my $cut = substr($para, 0, 160);
    $cut =~ s/\s+\S*\z//;
    $cut =~ s/[\s,;:\-]+\z//;
    return "$cut...";
}

sub usage {
    print STDERR "Usage: missing_excerpts.pl [--repo DIR] [--year YYYY] [--count|--by-year] [--suggest]\n";
    exit $_[0];
}
