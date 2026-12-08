#!/usr/bin/env bash
# Run a command inside the running test VM over its serial console and print the output.
# Uses the throwaway test login (scripts/vm-test-layer). Test VM only.
#   scripts/vm-exec.sh 'free -m'            (gives up after 6 s)
#   scripts/vm-exec.sh 'long command' 20    (a slow command: up to 20 s)
# It types only after it sees each prompt (login:, the password prompt in any language, the shell), and returns as
# soon as the command ends, so a slow getty or a half-finished earlier login can't make
# it type the password as the user name. A step that never comes says which on stderr.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -S "${VM_SOCKETS:-output}/serial.sock" ] || { echo "No VM running (${VM_SOCKETS:-output}/serial.sock missing)" >&2; exit 1; }
CMD="$1"; WAIT="${2:-6}"
MARK="ONI$$"
LOG="${VM_SOCKETS:-output}/serial.log"
: > "$LOG"
# The password prompt follows the system language (Password:, Passwort:, Mot de passe :),
# so any prompt ending in ":" except login: is it.
PW='^[^$]*[^n] *[:：] *$'
clean() { tr -d '\r' < "$LOG" | sed 's/\x1b\][^\\]*\\//g; s/\x1b\[[0-9;?]*[a-zA-Z]//g'; }
# seen PATTERN SECONDS: wait until the console has printed PATTERN (since the last mark)
seen() {
    local end=$(( SECONDS + $2 ))
    until clean | tail -n 3 | grep -q -- "$1"; do
        [ "$SECONDS" -ge "$end" ] && { echo "vm-exec: no '$1' within $2 s" >&2; return 1; }
        sleep 0.3
    done
}
{
    printf '\003\r'                          # end whatever was half typed, ask for a prompt
    for _ in 1 2 3; do                      # a shell left logged in: log it out first
        seen 'login: *$\|\$ *$\|[:：] *$' 10 || break
        clean | tail -n 1 | grep -q 'login: *$' && break
        clean | tail -n 1 | grep -q "$PW" && { printf '\r'; sleep 3; printf '\r'; continue; }
        printf 'exit\r'; sleep 1
    done
    seen 'login: *$' 15 && printf 'oni\r' \
    && seen "$PW" 10 && printf 'oni\r' \
    && seen '\$ *$' 15 \
    && printf 'export TERM=dumb PAGER=cat SYSTEMD_PAGER=cat; echo %s-BEGIN; %s; echo %s-END\r' "$MARK" "$CMD" "$MARK" \
    && { seen "^${MARK}-END" "$WAIT" || true; }
    printf 'exit\r'; sleep 0.5
} | socat - "unix-connect:${VM_SOCKETS:-output}/serial.sock" >/dev/null 2>&1
clean | sed -n "/^${MARK}-BEGIN/,/^${MARK}-END/p" | sed '1d;$d'
