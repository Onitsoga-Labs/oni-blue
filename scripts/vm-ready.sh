#!/usr/bin/env bash
# Test VM only. Wait until the running test VM can be tested, one step at a time, with a
# time limit on each step and a line per step, so a stuck boot shows at once instead of
# as a check that hangs later. Exits 0 when ready, 1 with the step that failed.
#   scripts/vm-ready.sh            after scripts/test-vm.sh --boot (or a test install)
# Steps: serial console up, serial login works, oni's desktop (DMS) running, oni's
# desktop in front (GDM 51 put its login screen over the automatic login; greetd
# shouldn't, the step stays until a VM run proves it), a
# screenshot works (grim needs a desktop that draws).
set -uo pipefail
cd "$(dirname "$0")/.."
T0=$(date +%s)
say() { printf '[%3ss] %s\n' "$(( $(date +%s) - T0 ))" "$*"; }
fail() { say "FAIL $*"; exit 1; }
# step NAME LIMIT CHECK...: retry CHECK every 5 s until it works or LIMIT seconds pass
step() {
    local name=$1 limit=$2; shift 2
    local end=$(( $(date +%s) + limit ))
    until "$@"; do
        [ "$(date +%s)" -ge "$end" ] && fail "$name (gave up after ${limit}s)"
        sleep 5
    done
    say "ok   $name"
}
inside() { timeout 40 scripts/vm-exec.sh "$1" 12 2>/dev/null; }
has() { inside "$1" | grep -q "$2"; }

step "serial console" 180 test -S "${VM_SOCKETS:-output}/serial.sock"
step "serial login (oni / oni)" 180 has 'echo LOGIN-OK' 'LOGIN-OK'
step "oni's desktop running (DMS)" 240 has 'systemctl --user -q is-active dms.service && echo DMS-UP' 'DMS-UP'
FRONT='echo oni | sudo -S -p "" loginctl activate "$(loginctl show-user oni -p Display --value)" && echo FRONT-OK'
step "oni's desktop in front" 60 has "$FRONT" 'FRONT-OK'
SHOT='sudo -u oni XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-1 timeout 10 grim /tmp/ready.png && echo SHOT-OK'
step "screenshot works" 60 has "$SHOT" 'SHOT-OK'
say "READY"
