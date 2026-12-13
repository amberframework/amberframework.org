#!/usr/bin/env bash
# Renders the home page in headless Chrome with reduced motion, which makes the
# terminal replay write every line at once through the same code path and the
# same [data-terminal-line] selection the animation uses, then checks that the
# replay shows the Homebrew 7 tap, trust and install commands first, in order.
# Usage: scripts/check_home_replay_rendered.sh http://127.0.0.1:3212/
set -euo pipefail

url="${1:?usage: scripts/check_home_replay_rendered.sh URL}"
chrome="${CHROME:-google-chrome}"
profile="$(mktemp -d)"
trap 'rm -rf "$profile"' EXIT

rendered="$("$chrome" --headless=new --disable-gpu --no-sandbox --no-first-run \
  --user-data-dir="$profile" --force-prefers-reduced-motion --window-size=1440,2400 \
  --virtual-time-budget=10000 --dump-dom "$url" 2>/dev/null)"

shown_commands="$(printf '%s\n' "$rendered" \
  | grep -o '<span class="terminal-command" data-terminal-output="">[^<]*</span>' \
  | sed 's/<[^>]*>//g' | head -n 4)"
expected_commands="brew tap crimson-knight/agent-crystal
brew tap amberframework/amber_cli
brew trust --formula crimson-knight/agent-crystal/agent-crystal amberframework/amber_cli/minecart amberframework/amber_cli/amber_cli
brew install amberframework/amber_cli/amber_cli"

if [ "$shown_commands" != "$expected_commands" ]; then
  echo "The rendered home page replay must show the two taps, the trust line and the install line first, in that order. It shows:" >&2
  printf '%s\n' "$shown_commands" >&2
  exit 1
fi

echo "Rendered home page replay shows the Homebrew tap, trust and install commands in order"
