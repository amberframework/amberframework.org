#!/usr/bin/env bash
# Waits for the harness server started by scripts/serve_harness.py and prints
# its base URL. Fails with a specific message, within about 30 seconds, when the
# server exits or never reports its port (10s), or when the harness page does
# not answer with success (10 tries, each limited to 2s).
# Usage: scripts/wait_for_harness.sh SERVER_PID PORT_FILE
set -euo pipefail

server_pid="${1:?usage: scripts/wait_for_harness.sh SERVER_PID PORT_FILE}"
port_file="${2:?usage: scripts/wait_for_harness.sh SERVER_PID PORT_FILE}"

for attempt in $(seq 1 50); do
  [ -s "$port_file" ] && break
  if ! kill -0 "$server_pid" 2>/dev/null; then
    echo "harness server exited before reporting its port" >&2
    exit 1
  fi
  sleep 0.2
done
if [ ! -s "$port_file" ]; then
  echo "harness server did not report its port within 10s" >&2
  exit 1
fi
port="$(cat "$port_file")"
for attempt in $(seq 1 10); do
  if curl --fail --silent --max-time 2 "http://127.0.0.1:${port}/home_replay.html" >/dev/null; then
    echo "http://127.0.0.1:${port}"
    exit 0
  fi
  sleep 0.5
done
echo "harness page at http://127.0.0.1:${port}/home_replay.html did not answer with success in 10 tries" >&2
exit 1
