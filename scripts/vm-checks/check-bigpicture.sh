#!/bin/bash
# Test VM only (account oni/oni). Steam's Big Picture stays full screen (rules.lua,
# owner 2026-12-03): stand-in windows with Steam's class and title (GTK, no Steam needed).
# Big Picture opens full screen; a game it starts takes the screen (and keeps it awake); when the game quits,
# Big Picture is full screen again; a launcher closing while the game runs takes nothing.
# Run by scripts/vm-checks/run.sh bigpicture. Writes /mnt/oniout/check-bigpicture.txt, bp-*.png.
O=/mnt/oniout
exec > $O/check-bigpicture.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
shot() { sleep "${2:-1}"; as timeout 30 grim $O/bp-$1.png; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
# fs CLASS: that window's fullscreen state (0 none, 1 maximized, 2 fullscreen)
fs() { as hyprctl clients -j | jq -r --arg c "$1" '[.[] | select(.class == $c)][0].fullscreen // "gone"'; }

cat > /tmp/bp-win.py <<'EOF'
import sys, gi
gi.require_version("Gtk", "4.0")
from gi.repository import GLib, Gtk
GLib.set_prgname(sys.argv[1])          # the Wayland app id, which Hyprland calls the class
w = Gtk.Window(title=sys.argv[2]); w.set_child(Gtk.Label(label=sys.argv[2]))
if sys.argv[3] == "fullscreen": w.fullscreen()
w.connect("close-request", lambda *_: loop.quit()); w.present()
loop = GLib.MainLoop(); loop.run()
EOF
win() { as python3 /tmp/bp-win.py "$@" & sleep 0.3; }
# Quit a stand-in like a game exits (sudo doesn't pass on our own kill to its child)
quit() { pkill -f "bp-win.py $1 " ; sleep 2; }
pkill -f bp-win.py; sleep 1

echo "config errors: $(as hyprctl configerrors 2>&1 | tr '\n' ' ')"
ok "Hyprland takes ONI BLUE's rules with no error" "! as hyprctl configerrors 2>&1 | grep -q 'rules.lua'"
ws0=$(as hyprctl activeworkspace -j | jq .id)
as hyprctl dispatch workspace empty >/dev/null 2>&1 || as hyprctl eval 'hl.dispatch(hl.dsp.focus({ workspace = "empty" }))' >/dev/null
sleep 1
win steam "Steam Big Picture Mode" window; sleep 2.5
ok "Big Picture opens full screen" "[ \"\$(fs steam)\" = 2 ]"
shot 1-bigpicture

win steam_app_1 "A game" fullscreen; sleep 2.5
ok "a game it starts takes the screen" "[ \"\$(fs steam_app_1)\" = 2 ]"
ok "a full-screen game keeps the screen awake (oni-games)" "[ \"\$(as hyprctl clients -j | jq '[.[] | select(.class == \"steam_app_1\")][0].inhibitingIdle')\" = true ]"
shot 2-game
quit steam_app_1
ok "when the game quits, Big Picture is full screen again" "[ \"\$(fs steam)\" = 2 ]"
shot 3-back

# A game with a launcher: the launcher closes while the game still runs
win steam_app_2 "Launcher" window; sleep 2
win steam_app_3 "Game" fullscreen; sleep 2.5
quit steam_app_2
ok "a launcher closing leaves the running game full screen" "[ \"\$(fs steam_app_3)\" = 2 ]"
quit steam_app_3
ok "... and Big Picture comes back after the game" "[ \"\$(fs steam)\" = 2 ]"

# Any other window is left alone: a plain window closing next to another plain one
win org.oniblue.plain1 "Plain 1" window; win org.oniblue.plain2 "Plain 2" window; sleep 2.5
quit org.oniblue.plain1
ok "other apps aren't made full screen" "[ \"\$(fs org.oniblue.plain2)\" = 0 ]"
pkill -f bp-win.py; sleep 1
as hyprctl dispatch workspace "$ws0" >/dev/null 2>&1 || as hyprctl eval "hl.dispatch(hl.dsp.focus({ workspace = $ws0 }))" >/dev/null 2>&1
echo "passed $P, failed $F"
