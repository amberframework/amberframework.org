#!/usr/bin/env bash
# Opens a page in headless Chrome under a virtual time budget, prints the text
# of its <pre id="result">, and exits 1 unless that ends with DONE and has no
# FAIL line. A wall-clock deadline (scripts/with_deadline.sh) bounds the whole
# run, because the virtual time budget bounds only the page's clock; a run that
# passes the deadline fails even if it printed a result first.
# Usage: scripts/run_page_virtual_time.sh CHROME URL DEADLINE_SECONDS [reduced]
set -euo pipefail

chrome="${1:?usage: scripts/run_page_virtual_time.sh CHROME URL DEADLINE_SECONDS [reduced]}"
url="${2:?usage: scripts/run_page_virtual_time.sh CHROME URL DEADLINE_SECONDS [reduced]}"
deadline="${3:?usage: scripts/run_page_virtual_time.sh CHROME URL DEADLINE_SECONDS [reduced]}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
extra=()
if [ "${4:-}" = reduced ]; then extra=(--force-prefers-reduced-motion); fi

run_status=0
"$(dirname "$0")/with_deadline.sh" "$deadline" "$chrome" --headless --no-sandbox --disable-gpu --no-first-run \
  --user-data-dir="$work/profile" --disable-web-security --disable-site-isolation-trials \
  ${extra[@]+"${extra[@]}"} --virtual-time-budget=600000 --dump-dom "$url" \
  >"$work/dom.html" 2>/dev/null </dev/null || run_status=$?

result="$(perl -0ne 'print $1 if /<pre id="result">(.*?)<\/pre>/s' "$work/dom.html")"
printf '%s\n' "$result"
if [ "$run_status" -ne 0 ]; then
  echo "FAIL Chrome exited with status ${run_status} (124 means the ${deadline}s deadline passed)"
  exit 1
fi
if ! printf '%s\n' "$result" | grep -qx 'DONE' || printf '%s\n' "$result" | grep -q '^FAIL'; then
  exit 1
fi
