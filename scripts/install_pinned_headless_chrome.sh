#!/usr/bin/env bash
# Installs Chrome for Testing's headless shell at an exact version, verified by
# SHA-256, for scripts/check_home_replay_rendered.sh. Linux x86-64 only (CI).
# Usage: scripts/install_pinned_headless_chrome.sh DIR; prints the executable.
set -euo pipefail

version="159.0.8154.59"
sha256="175781202ddace36fc99c5f7ea3d610bb43a6e0bebe318ac61fd4480b0d3f693"
dir="${1:?usage: scripts/install_pinned_headless_chrome.sh DIR}"
archive="$dir/chrome-headless-shell-linux64.zip"

mkdir -p "$dir"
curl --fail --silent --show-error --location --output "$archive" \
  "https://storage.googleapis.com/chrome-for-testing-public/${version}/linux64/chrome-headless-shell-linux64.zip"
echo "${sha256}  ${archive}" | sha256sum --check --strict >&2
unzip -q -o "$archive" -d "$dir"
echo "$dir/chrome-headless-shell-linux64/chrome-headless-shell"
