#!/usr/bin/env bash
# Checks that both ways the rendered check runs Chrome give up on a browser
# that never answers: scripts/run_page_in_chrome.py must exit 1 within its
# deadline and name the request it was waiting on, and scripts/with_deadline.sh
# (around the virtual-time runs) must kill it and exit 124.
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
started=$SECONDS
status=0
"$(dirname "$0")/with_deadline.sh" 2 "$silent_browser" 2>/dev/null || status=$?
elapsed=$((SECONDS - started))
if [ "$status" -ne 124 ] || [ "$elapsed" -gt 10 ]; then
  echo "with_deadline.sh did not stop a silent browser: status $status after ${elapsed}s" >&2
  exit 1
fi
status=0
"$(dirname "$0")/with_deadline.sh" 5 true || status=$?
if [ "$status" -ne 0 ]; then
  echo "with_deadline.sh changed a finished command's status to $status" >&2
  exit 1
fi
echo "run_page_in_chrome.py and with_deadline.sh give up on a silent browser within their deadlines"
