#!/usr/bin/env bash
# Runs a command in its own process group and, when SECONDS of wall-clock time
# pass, kills the whole group (the command and every process it started) and
# exits 124, as coreutils timeout does (macOS has no timeout command).
# Otherwise exits with the command's own status. Perl's alarm does the timing,
# so no watchdog process outlives the command.
# Usage: scripts/with_deadline.sh SECONDS COMMAND [ARG...]
set -euo pipefail

seconds="${1:?usage: scripts/with_deadline.sh SECONDS COMMAND [ARG...]}"
shift
exec perl -e '
  my $seconds = shift;
  my $pid = fork;
  die "fork failed: $!" unless defined $pid;
  if ($pid == 0) { setpgrp(0, 0); exec @ARGV or exit 127 }
  $SIG{ALRM} = sub {
    kill "KILL", -$pid;
    waitpid($pid, 0);
    print STDERR "deadline of ${seconds}s passed: @ARGV\n";
    exit 124;
  };
  alarm $seconds;
  waitpid($pid, 0);
  my $status = ($? & 127) ? 128 + ($? & 127) : $? >> 8;
  kill "KILL", -$pid;
  exit $status;
' "$seconds" "$@"
