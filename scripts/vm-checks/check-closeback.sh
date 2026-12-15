#!/bin/bash
# Test VM only (account oni/oni). Security and AI Tools keep their window while a change
# runs: Super+Q asks Hyprland to close it (oni-close-confirm), and it comes straight back.
# AI Tools comes back once with its warning, and Super+Q again within 6 s quits it. Each
# app runs as a copy in /tmp with its "a change runs" flag on; the keys go through a real
# keyboard (press.py), and Hyprland's own events say what closed and what opened. Last, the
# real Security app with nothing running quits on Super+Q.
# Run by scripts/vm-checks/run.sh closeback. Writes /mnt/oniout/check-closeback.txt, cb-*.png.
O=/mnt/oniout
exec > $O/check-closeback.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
win() { as hyprctl clients -j | jq -r --arg t "$1" '[.[] | select(.title == $t and (.class | startswith("com.onitsoga.OniBlue.")))][0].address // empty'; }
until_win() { for _ in $(seq 60); do [ -n "$(win "$1")" ] && return 0; sleep 0.25; done; return 1; }
front() {
    as hyprctl dispatch focuswindow "title:^($1)\$" >/dev/null 2>&1; sleep 0.5
    echo "      in front: $(as hyprctl activewindow -j | jq -r '.title')"
}
running() { as systemctl --user -q is-active "$1"; }
stopped() { for _ in $(seq 20); do running "$1" || return 0; sleep 0.25; done; return 1; }
shot() { sleep 0.8; as timeout 30 grim "$O/cb-$1.png"; }
# Hyprland's events (closewindow>>ADDR, openwindow>>ADDR,WS,CLASS,TITLE) for $2 s into $1
listen() {
    as timeout "$2" python3 -c '
import socket, sys
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1])
for line in s.makefile("r", errors="replace"): print(line.rstrip(), flush=True)
' "$R/hypr/$SIG/.socket2.sock" > "$1" 2>/dev/null &
    sleep 0.5
}
# In events file $1: window $2 closed, and a Quickshell window opened after that
back() { awk -v c="closewindow>>${2#0x}" '$0 == c { s = 1; next } s && /^openwindow>>/ && /,com\.onitsoga\.OniBlue\./ { o = 1 } END { exit !o }' "$1"; }
closed() { grep -qx "closewindow>>${2#0x}" "$1"; }

as pkill -f 'oni-blue/(security|ai-tools)-app/shell.qml' 2>/dev/null; sleep 1
T=$(mktemp -d /tmp/closeback.XXXXXX); chmod 755 "$T"
# -L: OniI18n.qml and OniWindowButtons.qml are links to ../i18n and ../qml
copy() { cp -rL "/usr/share/oni-blue/$1" "$T/$1"; sed -i "$2" "$T/$1/shell.qml"; chown -R oni "$T/$1"; }

# --- Security, while a change runs -----------------------------------------------------------
copy security-app 's/^    property bool busy: false$/    property bool busy: true/'
ok "Security copy: a change runs" "grep -qx '    property bool busy: true' $T/security-app/shell.qml"
as systemd-run --user --collect --quiet --unit cb-security qs -n -p "$T/security-app/shell.qml"
ok "Security: the window opens" "until_win Security"
sleep 1; front Security; a=$(win Security)
listen "$T/ev-sec.txt" 5; python3 $O/press.py super+q; sleep 4.5
ok "Security: Super+Q closes the window" "closed $T/ev-sec.txt $a"
ok "Security: it comes straight back" "back $T/ev-sec.txt $a && [ -n \"\$(win Security)\" ]"
ok "Security: the app keeps running" "running cb-security"
shot security-back
front Security; a=$(win Security)
listen "$T/ev-esc.txt" 3; python3 $O/press.py esc; sleep 2.5
ok "Security: Escape leaves the window open" "! grep -q '^closewindow>>' $T/ev-esc.txt && [ \"\$(win Security)\" = $a ]"
shot security-esc
as systemctl --user stop cb-security 2>/dev/null; sleep 1

# --- AI Tools, while a change runs -----------------------------------------------------------
copy ai-tools-app 's/^\(    property var job: \)null\( *\/\/ the one running\)$/\1({ row: "closeback", name: "Test" })\2/'
ok "AI Tools copy: a change runs" "grep -q '^    property var job: ({ row: \"closeback\"' $T/ai-tools-app/shell.qml"
as systemd-run --user --collect --quiet --unit cb-aitools qs -n -p "$T/ai-tools-app/shell.qml"
ok "AI Tools: the window opens" "until_win 'AI Tools'"
sleep 1; front 'AI Tools'; a=$(win 'AI Tools')
listen "$T/ev-ai1.txt" 4; python3 $O/press.py super+q; sleep 3.5
ok "AI Tools: Super+Q closes the window" "closed $T/ev-ai1.txt $a"
ok "AI Tools: it comes straight back" "back $T/ev-ai1.txt $a && [ -n \"\$(win 'AI Tools')\" ]"
ok "AI Tools: the app keeps running" "running cb-aitools"
as timeout 30 grim "$O/cb-aitools-warning.png"
sleep 4   # the warning's 6 s are over: the next Super+Q brings it back again
front 'AI Tools'; a=$(win 'AI Tools')
listen "$T/ev-ai2.txt" 3; python3 $O/press.py super+q; sleep 2.5
ok "AI Tools: after 6 s, Super+Q brings it back again" "back $T/ev-ai2.txt $a && running cb-aitools"
front 'AI Tools'; python3 $O/press.py super+q
ok "AI Tools: Super+Q twice in 6 s quits" "stopped cb-aitools && [ -z \"\$(win 'AI Tools')\" ]"
as systemctl --user stop cb-aitools 2>/dev/null

# --- The real Security app, nothing running --------------------------------------------------
as systemd-run --user --collect --quiet --unit cb-idle /usr/libexec/oni-blue/security-app
ok "Security, nothing running: the window opens" "until_win Security"
sleep 1; front Security; python3 $O/press.py super+q
ok "Security, nothing running: Super+Q quits it" "stopped cb-idle && [ -z \"\$(win Security)\" ]"
as systemctl --user stop cb-idle 2>/dev/null

rm -rf "$T"
echo "passed $P, failed $F"
