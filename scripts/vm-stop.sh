#!/usr/bin/env bash
# Test VM only. Stop the running test VM: ask QEMU to quit, wait up to 15 s, then force it.
# Says what it did, and fails if it's still running, so a second VM never starts next to a
# stuck one (they would fight over the same disk). Only the QEMU that run-vm.sh started from
# this checkout on these sockets (VM_SOCKETS, default output/): other VMs on this PC, and
# other checkouts' test VMs, are left alone.
set -uo pipefail
cd "$(dirname "$0")/.."
SOCK="${VM_SOCKETS:-output}"
HERE="$(pwd -P)"
# By process name first (a match on the whole command line also finds shells and apps
# whose arguments mention QEMU), then this checkout's folder and monitor socket
pids() {
  ps -eo pid=,comm= | awk '$2 ~ /qemu-system/ {print $1}' | while read -r p; do
    [ "$(readlink "/proc/$p/cwd" 2>/dev/null)" = "$HERE" ] || continue
    tr '\0' '\n' < "/proc/$p/cmdline" 2>/dev/null | grep -Fx -- "unix:$SOCK/monitor.sock,server,nowait" >/dev/null && echo "$p"
  done
}
P=$(pids)
[ -z "$P" ] && { echo "No VM running."; rm -f "$SOCK/serial.sock"; exit 0; }
kill $P 2>/dev/null
for _ in $(seq 1 15); do [ -z "$(pids)" ] && { echo "VM stopped."; rm -f "$SOCK/serial.sock"; exit 0; }; sleep 1; done
echo "VM didn't quit in 15 s; forcing it."
kill -9 $(pids) 2>/dev/null; sleep 2
[ -z "$(pids)" ] || { echo "FAIL: QEMU still running: $(pids)" >&2; exit 1; }
rm -f "$SOCK/serial.sock"; echo "VM stopped (forced)."
