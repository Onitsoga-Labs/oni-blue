#!/bin/bash
# Test VM only (account oni/oni). ONI-191: the Firewall page of the Security app (its own Quickshell window),
# with its rules (owner, 2026-12-07: named, editable, the defaults all off).
# Run by scripts/vm-checks/run.sh firewall, or as root with oni on the desktop:
#   sudo mount -t 9p oniout /mnt/oniout && sudo bash /mnt/oniout/check-firewall.sh
# Writes /mnt/oniout/check-firewall.txt and fw-*.png. Changes go through pkexec and DMS's
# password prompt, as the window's do. It leaves the SSH rule on for the reboot check
# (after the reboot: ujust firewall status shows it; `close 22/tcp` turns it off).
O=/mnt/oniout
exec > $O/check-firewall.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
shot() { sleep "${2:-1.5}"; as timeout 30 grim $O/fw-$1.png; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
FW=/usr/libexec/oni-blue/firewall
SAVED=/etc/oni-blue/firewall-rules.json
tcp() { nft get element inet oni_blue open_tcp "{ $1 }"; }
udp() { nft get element inet oni_blue open_udp "{ $1 }"; }
rule() { jq -e --arg id "$1" ".rules[] | select(.id == \$id) | $2" $SAVED; }
idof() { jq -r --arg n "$1" '.rules[] | select(.name == $n) | .id' $SAVED; }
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
# The first load, as at boot, in the unit's own sandbox: no saved file, a line `open` wrote before rules
rm -f $SAVED; mkdir -p /etc/oni-blue/firewall.d
echo 'add element inet oni_blue open_tcp { 25565 }' >> /etc/oni-blue/firewall.d/local.nft
t0=$(date '+%Y-%m-%d %H:%M:%S'); systemctl restart oni-firewall.service
ok "first load saves the rules"       "jq -e '.version == 1 and (.rules | length) >= 6' $SAVED"
ok "an old open line became a rule, on" "rule port-25565-tcp '.on == true' && tcp 25565"
ok "old open/close lines moved out of local.nft" "! grep -qE '^(add|delete) element inet oni_blue open_' /etc/oni-blue/firewall.d/local.nft"
ok "no write errors at load"          "! journalctl -u oni-firewall.service --since '$t0' | grep -i 'read-only\|couldn.t write'"
$FW rule-delete port-25565-tcp >/dev/null
ok "list as oni: on, the six defaults" "as $FW list | jq -e '.state == \"on\" and ([.rules[].id] | contains([\"ssh\",\"web\",\"localsend\",\"kdeconnect\",\"syncthing\",\"steam\"]))'"
# A known start: SSH and LocalSend off (an older VM may have had 22 open)
$FW rule-on ssh off >/dev/null; $FW rule-on localsend off >/dev/null
ok "22 closed with SSH off"           "! tcp 22"
ok "53317 closed with LocalSend off (above 1024)" "! tcp 53317 && ! udp 53317"
ok "ports no rule names: 8080 open"   "tcp 8080"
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

priv rule-on ssh on; echo "pkexec SSH on: $?"
ok "SSH on through pkexec: 22 open"   "tcp 22"
ok "saved on"                         "rule ssh '.on == true'"
ok "list shows it"                    "as $FW list | jq -e '.rules[] | select(.id == \"ssh\") | .on'"
shot ssh-on 4

priv rule-on localsend on
ok "LocalSend on: TCP and UDP open (one prompt)" "tcp 53317 && udp 53317"
priv rule-on localsend off
ok "LocalSend off: both closed"       "! tcp 53317 && ! udp 53317"

# A rule of your own, below 1024 so its effect shows: add, edit, delete
priv rule-save new "Rsync test" 873 tcp on
id=$(idof "Rsync test"); echo "new rule: $id"
ok "new rule saved"                   "test -n '$id' && rule '$id' '.ports == \"873\" and .proto == \"tcp\"'"
ok "new rule: 873/tcp open"           "tcp 873"
shot rule-new 4
priv rule-save "$id" "Rsync and more" "874, 900-902" udp on
ok "edited: renamed, new ports and protocol" "rule '$id' '.name == \"Rsync and more\" and .ports == \"874, 900-902\" and .proto == \"udp\"'"
ok "edited: 873/tcp closed, 874 and 901/udp open" "! tcp 873 && udp 874 && udp 901 && ! tcp 874"
priv rule-delete "$id"
ok "deleted: gone, its ports closed"  "! rule '$id' . && ! udp 874 && ! udp 901"
# An off rule closes ports above 1024; on wins where rules overlap
priv rule-save new "Closed range" 9000-9001 tcp off
off=$(idof "Closed range")
ok "off rule closes 9000-9001"        "! tcp 9000 && ! tcp 9001 && tcp 9002"
priv rule-save new "Inside it" 9001 tcp on
in=$(idof "Inside it")
ok "on wins where they overlap"       "! tcp 9000 && tcp 9001"
$FW rule-delete "$off" >/dev/null; $FW rule-delete "$in" >/dev/null
ok "both deleted: 9000 back to open"  "tcp 9000 && ! rule '$off' . && ! rule '$in' ."

# Bad input changes nothing
before=$(md5sum < $SAVED)
ok "no name refused"                  "! $FW rule-save new '' 22 tcp on"
ok "port 70000 refused"               "! $FW rule-save new Bad 70000 tcp on"
ok "a range the wrong way refused"    "! $FW rule-save new Bad 10-5 tcp on"
ok "an unknown id refused"            "! $FW rule-on nosuchrule on"
ok "file unchanged"                   "test \"\$(md5sum < $SAVED)\" = '$before'"

# ujust ssh uses open/close 22/tcp: they turn the SSH rule over, no new rule
n=$(jq '.rules | length' $SAVED)
$FW close 22/tcp >/dev/null
ok "close 22/tcp: SSH rule off, no new rule" "! tcp 22 && rule ssh '.on == false' && test \$(jq '.rules | length' $SAVED) = $n"
$FW open 22/tcp >/dev/null
ok "open 22/tcp: SSH rule on"         "tcp 22 && rule ssh '.on == true'"

priv off
ok "off: service stopped"             "! systemctl -q is-active oni-firewall.service && ! nft list table inet oni_blue"
ok "off: stays off (disabled)"        "! systemctl -q is-enabled oni-firewall.service"
shot off 4
priv use-oni
ok "on again, SSH still open"         "systemctl -q is-active oni-firewall.service && tcp 22"
shot on-again 4

A=$(wins | jq -r '.[0].address'); as hyprctl eval "hl.dispatch(hl.dsp.window.close({ window = \"address:$A\" }))" >/dev/null; sleep 2
ok "closed: nothing left running"     "! pgrep -u oni -f security-app/shell.qml"
as systemctl --user stop oni-fw-web oni-fw-local 2>/dev/null
ok "no QML errors from the window"    "! journalctl _UID=1000 _SYSTEMD_USER_UNIT=oni-fw-app.service --since '$since' | grep -v 'Failed to register with host portal' | grep -i 'WARN\|ERROR\|TypeError\|ReferenceError'"
journalctl _UID=1000 _SYSTEMD_USER_UNIT=oni-fw-app.service --since "$since" | grep -iv 'INFO' | head -20
echo "pass $P fail $F"
