#!/usr/bin/env bash
# Checks that every way the rendered check runs Chrome gives up on a browser
# that stalls, within its deadline, and reports it as a failure:
# - run_page_in_chrome.py (real time) against a browser that never answers;
# - with_deadline.sh against a browser whose child process holds its output
#   open, which must be killed along with it;
# - run_page_virtual_time.sh against a browser that prints a passing result
#   and then stalls, which must still fail;
# that with_deadline.sh keeps a finished command's exit status; and that it
# accepts only deadlines from 1 to 86400 seconds.
set -euo pipefail

scripts="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0
fail() { echo "FAIL $1" >&2; failures=$((failures + 1)); }
marker="replay-check-stall-$$"

# Stand-in browsers. Each sleeps under a unique name so leftovers can be found.
printf '#!/bin/sh\nexec perl -e "\\$0=q(%s); sleep 60"\n' "$marker" > "$work/silent-browser"
printf '#!/bin/sh\nperl -e "\\$0=q(%s-child); sleep 60" &\nexec perl -e "\\$0=q(%s); sleep 60"\n' "$marker" "$marker" > "$work/browser-with-child"
printf '#!/bin/sh\necho "<pre id=\\"result\\">PASS stand-in\nDONE</pre>"\nexec perl -e "\\$0=q(%s); sleep 60"\n' "$marker" > "$work/browser-that-stalls"
chmod +x "$work"/*browser*

started=$SECONDS; status=0
output="$(python3 -I "$scripts/run_page_in_chrome.py" "$work/silent-browser" http://127.0.0.1:9/ 2)" || status=$?
elapsed=$((SECONDS - started))
if [ "$status" -ne 1 ] || [ "$output" != "FAIL no reply to Target.createTarget before the 2s deadline" ] || [ "$elapsed" -gt 10 ]; then
  fail "run_page_in_chrome.py and a silent browser: status $status after ${elapsed}s, output: $output"
fi

started=$SECONDS; status=0
output="$("$scripts/with_deadline.sh" 2 "$work/browser-with-child" 2>/dev/null)" || status=$?
elapsed=$((SECONDS - started))
if [ "$status" -ne 124 ] || [ "$elapsed" -gt 10 ]; then
  fail "with_deadline.sh and a browser whose child holds its output: status $status after ${elapsed}s"
fi
sleep 0.5
if pgrep -f "$marker" >/dev/null; then
  fail "with_deadline.sh left these running: $(pgrep -fl "$marker" | tr '\n' ' ')"
  pkill -f "$marker" || true
fi

started=$SECONDS; status=0
output="$("$scripts/run_page_virtual_time.sh" "$work/browser-that-stalls" http://127.0.0.1:9/ 2)" || status=$?
elapsed=$((SECONDS - started))
expected="PASS stand-in
DONE
FAIL Chrome exited with status 124 (124 means the 2s deadline passed)"
if [ "$status" -ne 1 ] || [ "$output" != "$expected" ] || [ "$elapsed" -gt 10 ]; then
  fail "run_page_virtual_time.sh and a browser that stalls after printing: status $status after ${elapsed}s, output: $output"
fi

status=0
"$scripts/with_deadline.sh" 5 sh -c 'exit 3' || status=$?
[ "$status" -eq 3 ] || fail "with_deadline.sh changed a finished command's status 3 to $status"

# Deadline bounds: 1 and 86400 are accepted; an empty value, 0 (which would
# switch the timer off), 86401, a non-number, a fraction and an overflowing
# number are refused with status 2 before the command runs, and so is a call
# with no command.
for seconds in 1 86400; do
  status=0
  "$scripts/with_deadline.sh" "$seconds" true || status=$?
  [ "$status" -eq 0 ] || fail "with_deadline.sh refused the valid deadline $seconds (status $status)"
done
for seconds in '' 0 86401 abc 1.5 99999999999999999999; do
  status=0
  message="$("$scripts/with_deadline.sh" "$seconds" touch "$work/ran" 2>&1)" || status=$?
  expected="with_deadline.sh: SECONDS must be a whole number from 1 to 86400, got '${seconds}'"
  if [ "$status" -ne 2 ] || [ "$message" != "$expected" ] || [ -e "$work/ran" ]; then
    fail "with_deadline.sh and the deadline '$seconds': status $status, message: $message"
  fi
done
status=0
message="$("$scripts/with_deadline.sh" 5 2>&1)" || status=$?
if [ "$status" -ne 2 ] || [ "$message" != "usage: scripts/with_deadline.sh SECONDS COMMAND [ARG...]" ]; then
  fail "with_deadline.sh with no command: status $status, message: $message"
fi

if pgrep -f "$marker" >/dev/null; then
  fail "stand-in browsers still running: $(pgrep -fl "$marker" | tr '\n' ' ')"
  pkill -f "$marker" || true
fi
if [ "$failures" -ne 0 ]; then
  echo "$failures stalled-browser case(s) failed" >&2
  exit 1
fi
echo "Every Chrome runner gives up on a stalled browser within its deadline"
