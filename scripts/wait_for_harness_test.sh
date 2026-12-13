#!/usr/bin/env bash
# Checks scripts/wait_for_harness.sh fails with its specific message, and in
# bounded time, when the server exits early, when it never reports a port, when the port's listener accepts
# connections but never answers (all tries used up), and when the page is
# missing; that the server never takes a port another listener holds; and that
# it prints the base URL for a working server.
set -euo pipefail

scripts="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
pids=()
cleanup() {
  for pid in ${pids[@]+"${pids[@]}"}; do kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; done
  rm -rf "$work"
}
trap cleanup EXIT
failures=0
fail() { echo "FAIL $1" >&2; failures=$((failures + 1)); }

expect() {
  local name="$1" want_status="$2" want_message="$3" pid="$4" port_file="$5" status=0 message started=$SECONDS
  message="$("$scripts/wait_for_harness.sh" "$pid" "$port_file" 2>&1)" || status=$?
  local elapsed=$((SECONDS - started))
  if [ "$status" != "$want_status" ] || [ "$message" != "$want_message" ] || [ "$elapsed" -gt 40 ]; then
    fail "$name: status $status after ${elapsed}s, message: $message"
  fi
}

# A server that exits before reporting a port.
false & dead_pid=$!
wait "$dead_pid" || true
expect "server exits early" 1 "harness server exited before reporting its port" "$dead_pid" "$work/none"

# A server that stays up but never reports a port.
sleep 60 & mute_pid=$!; pids+=($mute_pid)
expect "port never reported" 1 "harness server did not report its port within 10s" "$mute_pid" "$work/never"

# A listener that accepts and never answers.
python3 -I -c '
import socket, sys
s = socket.socket(); s.bind(("127.0.0.1", 0)); s.listen(16)
open(sys.argv[1], "w").write(str(s.getsockname()[1]))
held = []
while True:
    connection, _ = s.accept(); held.append(connection)
' "$work/silent-port" & pids+=($!)
expect "listener never answers" 1 "harness page at http://127.0.0.1:$(sleep 1; cat "$work/silent-port")/home_replay.html did not answer with success in 10 tries" "${pids[1]}" "$work/silent-port"

# An occupied port: while the silent listener above holds its port, the
# harness server must pick a different port and serve the page itself.
python3 -I "$scripts/serve_harness.py" "$scripts/../spec/browser" "$work/beside-port" >/dev/null 2>&1 & beside_pid=$!; pids+=($beside_pid)
sleep 1
if [ "$(cat "$work/beside-port")" = "$(cat "$work/silent-port")" ]; then
  fail "occupied port: harness server reported the port another listener holds"
fi
expect "occupied port" 0 "http://127.0.0.1:$(cat "$work/beside-port")" "$beside_pid" "$work/beside-port"

# A working server whose directory lacks the page.
mkdir -p "$work/empty"
python3 -I "$scripts/serve_harness.py" "$work/empty" "$work/empty-port" >/dev/null 2>&1 & pids+=($!)
sleep 1
expect "page missing" 1 "harness page at http://127.0.0.1:$(cat "$work/empty-port")/home_replay.html did not answer with success in 10 tries" "${pids[3]}" "$work/empty-port"

# The real harness.
python3 -I "$scripts/serve_harness.py" "$scripts/../spec/browser" "$work/real-port" >/dev/null 2>&1 & pids+=($!)
sleep 1
expect "working server" 0 "http://127.0.0.1:$(cat "$work/real-port")" "${pids[4]}" "$work/real-port"

if [ "$failures" -ne 0 ]; then
  echo "$failures harness startup case(s) failed" >&2
  exit 1
fi
echo "Harness startup fails clearly and in bounded time"
