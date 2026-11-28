#!/usr/bin/env bash
# Run a command inside the running test VM over its serial console and print the output.
# Uses the throwaway test login from disk_config/config.toml. Test VM only.
#   scripts/vm-exec.sh 'free -m'            (default wait: 6 s)
#   scripts/vm-exec.sh 'long command' 20    (wait longer for slow commands)
set -euo pipefail
cd "$(dirname "$0")/.."
[ -S output/serial.sock ] || { echo "No VM running (output/serial.sock missing)" >&2; exit 1; }
CMD="$1"; WAIT="${2:-6}"
MARK="ONI$$"
: > output/serial.log
{ sleep 1; printf '\r'; sleep 1; printf 'oni\r'; sleep 2; printf 'oni\r'; sleep 3
  printf 'export TERM=dumb PAGER=cat SYSTEMD_PAGER=cat; echo %s-BEGIN; %s; echo %s-END\r' "$MARK" "$CMD" "$MARK"
  sleep "$WAIT"; printf 'exit\r'; sleep 1; } | socat - unix-connect:output/serial.sock >/dev/null 2>&1
tr -d '\r' < output/serial.log | sed 's/\x1b\][^\\]*\\//g; s/\x1b\[[0-9;?]*[a-zA-Z]//g' \
  | sed -n "/^${MARK}-BEGIN/,/^${MARK}-END/p" | sed '1d;$d'
