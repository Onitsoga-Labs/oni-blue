#!/bin/bash
# Test VM only (account oni/oni). A virtual touchpad (touchpad.py, uinput) taps and swipes
# through libinput in Hyprland, as a laptop's does. A full-screen GTK window records the
# button each tap gives: one finger = left (1), two fingers = right (3, the context menu),
# like pressing the pad down with two fingers (owner, 2026-12-03). Then three fingers down
# close the overview, with Oni Blue's defaults and with the Windows style's "desktop".
# Run by scripts/vm-checks/run.sh touchpad. Writes /mnt/oniout/check-touchpad.txt, tp-*.png.
O=/mnt/oniout
exec > $O/check-touchpad.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
shot() { sleep "${2:-1}"; as timeout 30 grim $O/tp-$1.png; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
tp() { python3 $O/touchpad.py "$@"; }
overview() { as hyprctl layers -j | grep -q '"dms:workspace-overview"'; }

echo "tap-to-click: $(as hyprctl getoption input:touchpad:tap-to-click 2>&1 | head -1)"
echo "tap_button_map: $(as hyprctl getoption input:touchpad:tap_button_map 2>&1 | head -1)"

# The window that records buttons: one line per press in /tmp/tp-buttons
LOG=/tmp/tp-buttons; rm -f $LOG
cat > /tmp/tp-win.py <<'EOF'
import gi, sys
gi.require_version("Gtk", "4.0")
from gi.repository import Gtk
def act(app):
    w = Gtk.ApplicationWindow(application=app, title="oni-touchpad-check")
    g = Gtk.GestureClick(button=0)
    g.connect("pressed", lambda g, *a: open(sys.argv[1], "a").write(f"{g.get_current_button()}\n"))
    w.add_controller(g); w.set_child(Gtk.Label(label="touchpad check")); w.fullscreen(); w.present()
app = Gtk.Application(application_id="org.oniblue.TouchpadCheck"); app.connect("activate", act); app.run([])
EOF
as python3 /tmp/tp-win.py $LOG & WIN=$!
sleep 3
shot 0-window
last() { tail -1 $LOG 2>/dev/null; }

tp tap 1
ok "one-finger tap is a left click (button 1)" "[ \"\$(last)\" = 1 ]"
tp tap 2
ok "two-finger tap is a right click (button 3), like a two-finger press" "[ \"\$(last)\" = 3 ]"
echo "buttons seen: $(tr '\n' ' ' < $LOG 2>/dev/null)"
as hyprctl devices 2>/dev/null | grep -A2 -i "oni-check-touchpad" | head -3
kill $WIN 2>/dev/null; wait $WIN 2>/dev/null
# $! is the subshell that ran as(), not the window: close the window itself, or it stays
# full screen behind the next checks (the title bars check reads pixels next to windows)
pkill -u oni -f /tmp/tp-win.py

# Three fingers down close the overview: Oni Blue's default (closeOverview)
as dms ipc call hypr openOverview >/dev/null 2>&1; sleep 1.5
ok "the overview opened (for the swipe test)" "overview"
shot 1-overview 0.2
tp swipe 3 down; sleep 1
ok "default: three fingers down close the overview" "! overview"

# The Windows style's "desktop" (fixed 2026-12-03): closes the overview instead of
# jumping to an empty desktop while it's open
PS=/var/home/oni/.config/dms/plugin_settings.json
as cp $PS /tmp/tp-ps.bak
ws0=$(as hyprctl activeworkspace -j | jq .id)
as sh -c "jq '.oniGestures = ((.oniGestures // {}) + {enabled: true, swipe3down: \"desktop\"})' /tmp/tp-ps.bak > $PS"
as hyprctl reload >/dev/null; sleep 1.5
as dms ipc call hypr openOverview >/dev/null 2>&1; sleep 1.5
tp swipe 3 down; sleep 1
ok "Windows style: three fingers down close the overview" "! overview"
ok "... and stay on the same desktop" "[ \"\$(as hyprctl activeworkspace -j | jq .id)\" = $ws0 ]"
tp swipe 3 down; sleep 1
ok "Windows style: with no overview, three fingers down show an empty desktop" "[ \"\$(as hyprctl activeworkspace -j | jq .windows)\" = 0 ]"
shot 2-desktop
as cp /tmp/tp-ps.bak $PS; as hyprctl reload >/dev/null
as hyprctl dispatch workspace "$ws0" >/dev/null 2>&1 || as hyprctl eval "hl.dispatch(hl.dsp.focus({ workspace = $ws0 }))" >/dev/null 2>&1
echo "passed $P, failed $F"
