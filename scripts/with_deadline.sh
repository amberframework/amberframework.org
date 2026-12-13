#!/usr/bin/env bash
# Runs a command in its own process group and, when SECONDS of wall-clock time
# pass, kills the whole group (the command and every process it started) and
# exits 124, as coreutils timeout does (macOS has no timeout command).
# Otherwise exits with the command's own status. Perl's alarm does the timing,
# so no watchdog process outlives the command.
# Usage: scripts/with_deadline.sh SECONDS COMMAND [ARG...]   (SECONDS: 1 to 86400; anything else, or a missing command, exits 2)
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "usage: scripts/with_deadline.sh SECONDS COMMAND [ARG...]" >&2
  exit 2
fi
seconds="$1"
shift
# Perl's alarm treats 0 as "no timer", so only a whole number of seconds from
# 1 to 86400 (one day) is accepted.
if ! [[ "$seconds" =~ ^[1-9][0-9]{0,4}$ ]] || [ "$seconds" -gt 86400 ]; then
  echo "with_deadline.sh: SECONDS must be a whole number from 1 to 86400, got '${seconds}'" >&2
  exit 2
fi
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
