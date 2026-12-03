#!/bin/bash
# Test VM only (account oni/oni). ONI-191: the Firewall page of the Security app (its own Quickshell window).
# Run by scripts/vm-checks/run.sh firewall, or as root with oni on the desktop:
#   sudo mount -t 9p oniout /mnt/oniout && sudo bash /mnt/oniout/check-firewall.sh
# Writes /mnt/oniout/check-firewall.txt and fw-*.png. Opens 22/tcp through pkexec and
# DMS's password prompt, as the window does, and leaves it open for the reboot check
# (after the reboot: ujust firewall status shows 22; `close 22/tcp` puts it back).
O=/mnt/oniout
exec > $O/check-firewall.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
shot() { sleep "${2:-1.5}"; as timeout 30 grim $O/fw-$1.png; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
FW=/usr/libexec/oni-blue/firewall
open22() { nft get element inet oni_blue open_tcp '{ 22 }'; }
wins() { as hyprctl clients -j | jq '[.[] | select(.title == "Security" and .class == "org.quickshell")]'; }
# pkexec as oni from oni's user manager, as the window (under DMS's session) runs it:
# DMS's prompt comes up, the password goes in
priv() {
    as systemd-run --user --wait --collect --quiet pkexec $FW "$@" & local pid=$!
    sleep 3; shot "prompt-$1" 0; as wtype oni; as wtype -k Return
    wait $pid
}
since=$(date '+%Y-%m-%d %H:%M:%S')

ok "app installed"                    "test -x /usr/libexec/oni-blue/security-app && test -s /usr/share/oni-blue/security-app/shell.qml"
ok "launcher entry runs it"           "grep -qx 'Exec=/usr/libexec/oni-blue/security-app' /usr/share/applications/com.onitsoga.OniBlue.Security.desktop"
ok "no dash plugin in the image"      "test ! -e /etc/xdg/quickshell/dms-plugins/oniFirewall"
ok "polkit knows the action"          "pkaction --action-id com.onitsoga.oniblue.firewall"
ok "list as oni: on, JSON"            "as $FW list | jq -e '.state == \"on\"'"
ok "22 closed to start"               "! open22"
ok "nothing runs before it opens"     "! pgrep -u oni -f security-app/shell.qml"

# Two servers for Listening now: one the network can reach, one on localhost only
as systemd-run --user --collect --quiet --unit=oni-fw-web python3 -m http.server 8080 --bind 0.0.0.0
as systemd-run --user --collect --quiet --unit=oni-fw-local python3 -m http.server 8081 --bind 127.0.0.1
as systemd-run --user --collect --quiet --unit=oni-fw-app /usr/libexec/oni-blue/security-app firewall
sleep 4
ok "window open, floating (a settings window)" "wins | jq -e 'length == 1 and .[0].floating == true'"
as /usr/libexec/oni-blue/security-app firewall; sleep 1
ok "second launch: still one window"  "wins | jq -e 'length == 1'"
shot window 1

priv open 22/tcp; echo "pkexec open: $?"
ok "open 22/tcp through pkexec"       "open22"
ok "kept in local.nft"                "grep -qx 'add element inet oni_blue open_tcp { 22 }' /etc/oni-blue/firewall.d/local.nft"
ok "list shows it"                    "as $FW list | jq -e '.changes | index({open: true, spec: \"22/tcp\"})'"
shot ssh-on 4

priv close 53317/tcp 53317/udp; echo "pkexec close LocalSend: $?"
ok "LocalSend closed (two ports, one prompt)" "! nft get element inet oni_blue open_udp '{ 53317 }' && ! nft get element inet oni_blue open_tcp '{ 53317 }'"
priv open 53317/tcp 53317/udp
ok "LocalSend back to the default"    "nft get element inet oni_blue open_udp '{ 53317 }' && ! grep -q 53317 /etc/oni-blue/firewall.d/local.nft"

priv off
ok "off: service stopped"             "! systemctl -q is-active oni-firewall.service && ! nft list table inet oni_blue"
ok "off: stays off (disabled)"        "! systemctl -q is-enabled oni-firewall.service"
shot off 4
priv use-oni
ok "on again, 22 still open"          "systemctl -q is-active oni-firewall.service && open22"
shot on-again 4

A=$(wins | jq -r '.[0].address'); as hyprctl eval "hl.dispatch(hl.dsp.window.close({ window = \"address:$A\" }))" >/dev/null; sleep 2
ok "closed: nothing left running"     "! pgrep -u oni -f security-app/shell.qml"
as systemctl --user stop oni-fw-web oni-fw-local 2>/dev/null
ok "no QML errors from the window"    "! journalctl _UID=1000 _SYSTEMD_USER_UNIT=oni-fw-app.service --since '$since' | grep -i 'WARN\|ERROR\|TypeError\|ReferenceError'"
journalctl _UID=1000 _SYSTEMD_USER_UNIT=oni-fw-app.service --since "$since" | grep -iv 'INFO' | head -20
echo "pass $P fail $F"
