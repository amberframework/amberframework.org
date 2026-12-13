#!/usr/bin/env bash
# Runs spec/browser/home_replay.html against a running site in headless
# Chrome, once with the animation and once with reduced motion (virtual time),
# then its two real-clock cases (the automatic start and a reader's mouse
# wheel, driven by scripts/run_page_in_chrome.py) the same two ways, and fails on
# any FAIL line or when the checks do not finish. The harness is served from
# a port this run owns (scripts/serve_harness.py); --disable-web-security, in a throwaway profile, lets it
# read the site's frames.
# Usage: CHROME=<executable> scripts/check_home_replay_rendered.sh http://127.0.0.1:3212/
set -euo pipefail

base="${1:?usage: CHROME=<executable> scripts/check_home_replay_rendered.sh URL}"
chrome="${CHROME:?set CHROME to a pinned headless Chrome (scripts/install_pinned_headless_chrome.sh)}"
root="$(cd "$(dirname "$0")/.." && pwd)"

"$root/scripts/wait_for_harness_test.sh"
port_file="$(mktemp)"
python3 -I "$root/scripts/serve_harness.py" "$root/spec/browser" "$port_file" >/dev/null 2>&1 &
server_pid=$!
trap 'kill "$server_pid" 2>/dev/null || true; rm -f "$port_file"' EXIT
harness="$("$root/scripts/wait_for_harness.sh" "$server_pid" "$port_file")"

status=0
"$root/scripts/run_page_in_chrome_test.sh" || status=1
for motion in animated reduced; do
  extra_arg=""
  if [ "$motion" = reduced ]; then extra_arg=reduced; fi
  "$root/scripts/run_page_virtual_time.sh" "$chrome" \
    "${harness}/home_replay.html?base=${base}&motion=${motion}" \
    "${VIRTUAL_TIME_DEADLINE:-300}" $extra_arg || status=1
done

# The page's own start needs the real clock (see scripts/run_page_in_chrome.py).
for motion in animated reduced; do
  extra_arg=""
  if [ "$motion" = reduced ]; then extra_arg=reduced; fi
  if ! python3 -I "$root/scripts/run_page_in_chrome.py" "$chrome" \
    "${harness}/home_replay.html?base=${base}&motion=${motion}&only=automatic" 180 $extra_arg; then
    status=1
  fi
done

if [ "$status" -ne 0 ]; then
  echo "Home page replay rendered checks failed" >&2
  exit 1
fi
echo "Home page replay rendered checks passed"
