#!/usr/bin/perl -w
#
# Copyright 2026, Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
# Unit tests to ensure every module declaring $VERSION uses a PAUSE-compatible
# literal assignment matching dist_version in Build.PL.

use strict;
use warnings;

use ExtUtils::MakeMaker;
use File::Basename;
use File::Find;
use File::Spec;
use Test::More;

my $root_dir = File::Spec->rel2abs(File::Spec->catdir(dirname($0), ".."));
my $lib_dir  = File::Spec->catdir($root_dir, "lib");
unshift(@INC, $lib_dir);

# Read expected distribution version from Build.PL.
my $build_pl_path = File::Spec->catfile($root_dir, "Build.PL");
open(my $build_fh, "<", $build_pl_path)
  or die "Cannot open '$build_pl_path': $!";
my $build_pl_content = do { local $/; <$build_fh> };
close($build_fh);

my ($dist_version) =
  $build_pl_content =~ /dist_version\s*=>\s*["']([^"']+)["']/;
ok(
  defined $dist_version && $dist_version =~ /^\d+\.\d+\.\d+$/,
  "Parsed SemVer dist_version from Build.PL ($dist_version)."
);

my @versioned_files;
find({
    no_chdir   => 1,
    preprocess => sub {
      # Skip generated API version stub directories (V23, V24, ...).
      return grep { $_ !~ /^V\d+$/ } @_;
    },
    wanted => sub {
      my $file_path = $File::Find::name;
      return unless -f $file_path && $file_path =~ /\.pm$/;
      open(my $fh, "<", $file_path) or die "Cannot open '$file_path': $!";
      my $content = do { local $/; <$fh> };
      close($fh);

      return unless $content =~ /\$VERSION\s*=/;
      push(@versioned_files, [$file_path, $content]);
    },
  },
  $lib_dir
);

@versioned_files = sort { $a->[0] cmp $b->[0] } @versioned_files;

is(scalar(@versioned_files),
  18, "Found all 18 versioned modules in lib/Google/Ads/GoogleAds.");

for my $entry (@versioned_files) {
  my ($file_path, $content) = @$entry;
  my $rel_path = File::Spec->abs2rel($file_path, $root_dir);

  like(
    $content,
    qr/^our\s+\$VERSION\s*=\s*qv\(["']\Q$dist_version\E["']\);$/m,
    "$rel_path declares literal our \$VERSION = qv(\"$dist_version\");."
  );

  is(MM->parse_version($file_path),
    $dist_version,
    "$rel_path parses statically to $dist_version via MM->parse_version.");
}

# Verify runtime ->VERSION formatting used in x-goog-api-client headers.
require_ok("Google::Ads::GoogleAds::BaseService");
is(Google::Ads::GoogleAds::BaseService->VERSION,
  $dist_version,
  "Google::Ads::GoogleAds::BaseService->VERSION matches $dist_version.");

done_testing();
