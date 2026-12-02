#!/usr/bin/env bash
# Test VM only. Stop the running test VM: ask QEMU to quit, wait up to 15 s, then force it.
# Says what it did, and fails if a QEMU is still running, so a second VM never starts
# next to a stuck one (they would fight over the same disk).
set -uo pipefail
cd "$(dirname "$0")/.."
pids() { ps -eo pid=,comm= | awk '$2 ~ /qemu-system/ {print $1}'; }
P=$(pids)
[ -z "$P" ] && { echo "No VM running."; rm -f output/serial.sock; exit 0; }
kill $P 2>/dev/null
for _ in $(seq 1 15); do [ -z "$(pids)" ] && { echo "VM stopped."; rm -f output/serial.sock; exit 0; }; sleep 1; done
echo "VM didn't quit in 15 s; forcing it."
kill -9 $(pids) 2>/dev/null; sleep 2
[ -z "$(pids)" ] || { echo "FAIL: QEMU still running: $(pids)" >&2; exit 1; }
rm -f output/serial.sock; echo "VM stopped (forced)."
