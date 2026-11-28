#!/usr/bin/env bash
# Idle RAM check for the test VM (log in to Hyprland first, then wait a minute).
# Prints used memory and the biggest processes. Exits 1 if used RAM is over budget.
#   scripts/vm-ram.sh          budget 1000 MB
#   scripts/vm-ram.sh 900      custom budget in MB
set -euo pipefail
cd "$(dirname "$0")/.."
BUDGET="${1:-1000}"
OUT="$(scripts/vm-exec.sh 'echo USED=$(free -m | awk "/^Mem:/{print \$3}"); ps -eo rss,comm --sort=-rss --no-headers | head -15 | awk "{printf \"%6d MB  %s\\n\", \$1/1024, \$2}"' 8)"
echo "$OUT"
USED="$(sed -n 's/^USED=//p' <<<"$OUT")"
[ -n "$USED" ] || { echo "Could not read RAM from the VM" >&2; exit 2; }
if [ "$USED" -le "$BUDGET" ]; then
  echo "PASS: ${USED} MB used (budget ${BUDGET} MB)"
else
  echo "OVER: ${USED} MB used (budget ${BUDGET} MB)"; exit 1
fi
