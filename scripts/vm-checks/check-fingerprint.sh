#!/bin/bash
# Test VM only (account oni/oni). Fingerprints without a reader: libfprint's built-in
# virtual reader (FP_VIRTUAL_DEVICE), switched on for fprintd by a drop-in in /run (gone
# at the next restart). Adds a finger the way the Security app does
# (oni-auth finger-add, from the user's services like DMS), then unlocks DMS's lock screen
# and sudo with it, and checks a wrong finger fails. Run by scripts/vm-checks/run.sh fingerprint.
# SELinux stays enforcing except for fprintd itself (permissive while the check runs), which
# may not make the test reader's socket. Writes /mnt/oniout/check-fingerprint.txt and fp-*.png.
O=/mnt/oniout
exec > $O/check-fingerprint.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
shot() { sleep "${2:-1.5}"; as timeout 30 grim $O/fp-$1.png; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
SOCK=/run/fpvirt/sock
# One command per connection, as libfprint's own tests send them
fp() { python3 -c 'import socket,sys; s=socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.sendall(" ".join(sys.argv[2:]).encode()); s.shutdown(socket.SHUT_WR); s.recv(4096)' $SOCK "$@"; }
# oni-auth as DMS runs it: from the user's services, which polkit counts as the active session
us() { as systemd-run --user --wait --pipe --quiet "$@"; }
# A step that asks for the person's password (polkit auth_self_keep): type it in DMS's dialog
withpw() { as systemd-run --user --collect --quiet --unit "oni-fp-$1" -p StandardOutput=file:/tmp/fp-$1.out -p StandardError=file:/tmp/fp-$1.err "${@:2}"; sleep 3
    as systemctl --user -q is-active "oni-fp-$1" && python3 $O/press.py o n i enter; }
locked() { as dms ipc call lock isLocked 2>/dev/null | grep -qx true; }

semanage permissive -a fprintd_t
mkdir -p /run/systemd/system/fprintd.service.d
printf '[Service]\nRuntimeDirectory=fpvirt\nEnvironment=FP_VIRTUAL_DEVICE=%s\n' $SOCK > /run/systemd/system/fprintd.service.d/virtual.conf
systemctl daemon-reload; systemctl restart fprintd
for _ in $(seq 20); do [ -S $SOCK ] && break; sleep 0.5; done
fprintd-delete oni >/dev/null 2>&1
ok "status sees a reader, no finger" "us /usr/libexec/oni-blue/oni-auth status | jq -e '.finger == \"none\"'"

# Add: oni-auth from the user's services (where DMS runs it). fprintd asks for the person's
# password first (polkit auth_self_keep): DMS's own dialog, typed. Then touch each second.
rm -f /tmp/fp-*.out /tmp/fp-*.err
withpw add /usr/libexec/oni-blue/oni-auth finger-add
for _ in $(seq 6); do [ -S $SOCK ] && break; sleep 0.5; done
ok "after the password the reader opens (the virtual one)" "[ -S $SOCK ]"
for _ in $(seq 15); do sleep 1; fp SCAN oni-finger-1 2>/dev/null; grep -q '"ok"' /tmp/fp-add.out 2>/dev/null && break; done
sleep 1; echo "      add: $(cat /tmp/fp-add.out 2>/dev/null) / $(grep -c stage-passed /tmp/fp-add.err 2>/dev/null) stages"
ok "finger-add enrols from the user's services" "grep -q '\"ok\":true' /tmp/fp-add.out"
ok "status counts one finger" "us /usr/libexec/oni-blue/oni-auth status | jq -e '.finger == \"ready\" and .fingers == 1'"

# The page then turns on DMS's own setting; do what SettingsData.set does
S=/var/home/oni/.config/dms/settings.json
cp $S /tmp/fp-settings.bak
as sh -c "jq '.enableFprint = true' $S > $S.new && mv $S.new $S"
sleep 2

# Lock screen: a wrong finger leaves it locked, the added one opens it
as dms ipc call lock lock >/dev/null; sleep 3
ok "screen locks" "locked"
shot 1-locked 0.5
fp SCAN some-other-finger; sleep 3
ok "a wrong finger leaves it locked" "locked"
fp SCAN oni-finger-1; sleep 3
ok "the added finger unlocks the screen" "! locked"
shot 2-unlocked 0.5
locked && { echo oni | as dms ipc call lock unlock >/dev/null 2>&1; }

# sudo: the finger instead of the password (pam_fprintd, 10 s), no password typed. In a
# terminal, as from a terminal window: with none, sudo goes straight to the password (pam.d/sudo)
tsudo() { as timeout 20 python3 -c 'import os,pty,sys; sys.exit(os.waitstatus_to_exitcode(pty.spawn(sys.argv[1:])))' sudo -p '' true </dev/null; }
as sudo -k
( sleep 3; fp SCAN oni-finger-1 ) &
ok "sudo takes the finger" tsudo
wait
as sudo -k
( sleep 3; fp SCAN some-other-finger ) &
ok "sudo refuses a wrong finger (and no password)" "! tsudo"
wait

# Put it back: no finger, settings as they were, the real fprintd
withpw remove /usr/libexec/oni-blue/oni-auth finger-remove
for _ in $(seq 20); do grep -q '"ok"' /tmp/fp-remove.out 2>/dev/null && break; sleep 0.5; done
ok "finger-remove forgets it" "us /usr/libexec/oni-blue/oni-auth status | jq -e '.fingers == 0'"
fprintd-delete oni >/dev/null 2>&1
as cp /tmp/fp-settings.bak $S
rm -rf /run/systemd/system/fprintd.service.d; systemctl daemon-reload; systemctl restart fprintd
semanage permissive -d fprintd_t
echo "passed $P, failed $F"
