#!/usr/bin/env bash
# Runs spec/browser/home_replay.html against a running site in headless
# Chrome, once with the animation and once with reduced motion (virtual time),
# then its automatic-start case in real time the same two ways, and fails on
# any FAIL line or when the checks do not finish. The harness is served from
# its own local port; --disable-web-security, in a throwaway profile, lets it
# read the site's frames.
# Usage: CHROME=<executable> scripts/check_home_replay_rendered.sh http://127.0.0.1:3212/
set -euo pipefail

base="${1:?usage: CHROME=<executable> scripts/check_home_replay_rendered.sh URL}"
chrome="${CHROME:?set CHROME to a pinned headless Chrome (scripts/install_pinned_headless_chrome.sh)}"
harness_port="${HARNESS_PORT:-3219}"
root="$(cd "$(dirname "$0")/.." && pwd)"

python3 -m http.server "$harness_port" --bind 127.0.0.1 --directory "$root/spec/browser" >/dev/null 2>&1 &
server_pid=$!
trap 'kill "$server_pid" 2>/dev/null || true' EXIT
for attempt in $(seq 1 20); do
  curl --fail --silent "http://127.0.0.1:${harness_port}/home_replay.html" >/dev/null && break
  sleep 0.5
done

status=0
for motion in animated reduced; do
  profile="$(mktemp -d)"
  extra=()
  if [ "$motion" = reduced ]; then extra=(--force-prefers-reduced-motion); fi
  # A wall-clock deadline: the virtual time budget bounds only the page's
  # clock, not a browser that stalls.
  result="$("$root/scripts/with_deadline.sh" "${VIRTUAL_TIME_DEADLINE:-300}" "$chrome" --headless --no-sandbox --disable-gpu --no-first-run \
    --user-data-dir="$profile" --disable-web-security --disable-site-isolation-trials \
    ${extra[@]+"${extra[@]}"} --virtual-time-budget=600000 --dump-dom \
    "http://127.0.0.1:${harness_port}/home_replay.html?base=${base}&motion=${motion}" 2>/dev/null \
    | perl -0ne 'print $1 if /<pre id="result">(.*?)<\/pre>/s' || true)"
  rm -rf "$profile"
  printf '%s\n' "$result"
  if ! printf '%s\n' "$result" | grep -qx 'DONE' || printf '%s\n' "$result" | grep -q '^FAIL'; then
    status=1
  fi
done

# The page's own start needs the real clock (see scripts/run_page_in_chrome.py).
"$root/scripts/run_page_in_chrome_test.sh"
for motion in animated reduced; do
  extra_arg=""
  if [ "$motion" = reduced ]; then extra_arg=reduced; fi
  if ! python3 -I "$root/scripts/run_page_in_chrome.py" "$chrome" \
    "http://127.0.0.1:${harness_port}/home_replay.html?base=${base}&motion=${motion}&only=automatic" 180 $extra_arg; then
    status=1
  fi
done

if [ "$status" -ne 0 ]; then
  echo "Home page replay rendered checks failed" >&2
  exit 1
fi
echo "Home page replay rendered checks passed"
