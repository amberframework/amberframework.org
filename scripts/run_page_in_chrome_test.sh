#!/usr/bin/env bash
# Checks that scripts/run_page_in_chrome.py gives up on a browser that keeps
# its debugging pipe open without answering: it must exit 1 within its
# deadline and name the request it was waiting on.
set -euo pipefail

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
silent_browser="$work/silent-browser"
printf '#!/bin/sh\nexec sleep 60\n' > "$silent_browser"
chmod +x "$silent_browser"

started=$SECONDS
status=0
output="$(python3 -I "$(dirname "$0")/run_page_in_chrome.py" "$silent_browser" http://127.0.0.1:9/ 2)" || status=$?
elapsed=$((SECONDS - started))

if [ "$status" -ne 1 ] || [ "$output" != "FAIL no reply to Target.createTarget before the 2s deadline" ] || [ "$elapsed" -gt 10 ]; then
  echo "run_page_in_chrome.py did not give up on a silent browser: status $status after ${elapsed}s, output: $output" >&2
  exit 1
fi
echo "run_page_in_chrome.py gives up on a silent browser within its deadline"
