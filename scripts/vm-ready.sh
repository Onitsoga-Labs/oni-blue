#!/usr/bin/env bash
# Test VM only. Wait until the running test VM can be tested, one step at a time, with a
# time limit on each step and a line per step, so a stuck boot shows at once instead of
# as a check that hangs later. Exits 0 when ready, 1 with the step that failed.
#   scripts/vm-ready.sh            after scripts/test-vm.sh --boot (or a test install)
# Steps: serial console up, serial login works, oni's desktop (DMS) running, oni's
# desktop in front (GDM 51 put its login screen over the automatic login; greetd
# shouldn't, the step stays until a VM run proves it), screens on and unlocked, a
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
# DMS locks after 10 idle minutes and turns the screens off after 5; checks that press
# keys then type into the lock screen, and grim hangs on a screen that's off (2026-12-09:
# a test install left idle failed half the checks). A Shift tap from QEMU wakes the
# screens; DMS's lock IPC unlocks (test VM only). If the lock can't be undone (DMS died
# while locked), the step fails here, by name.
UNLOCK='export XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-1 HYPRLAND_INSTANCE_SIGNATURE="$(ls /run/user/1000/hypr | head -1)"; l() { timeout 5 hyprctl -j locked | jq -r .locked; }; [ "$(l)" = false ] || { timeout 10 dms ipc call lock unlock >/dev/null; sleep 2; }; [ "$(l)" = false ] && echo UNLOCKED-OK'
unlocked() {
    echo 'sendkey shift' | socat - "unix-connect:${VM_SOCKETS:-output}/monitor.sock" >/dev/null 2>&1
    has "$UNLOCK" 'UNLOCKED-OK'
}
step "screens on and unlocked" 60 unlocked
SHOT='sudo -u oni XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-1 timeout 10 grim /tmp/ready.png && echo SHOT-OK'
step "screenshot works" 60 has "$SHOT" 'SHOT-OK'
say "READY"
