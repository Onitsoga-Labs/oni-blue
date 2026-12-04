#!/bin/bash
# Test VM only (account oni/oni). The browser picker takes the keyboard when it opens, even
# when the mouse is over another window and not over the picker (owner, 2026-12-03): any
# key works at once. A window sits under the mouse, the picker opens, Escape (a virtual
# keyboard) must close it. Run by scripts/vm-checks/run.sh pickerfocus.
O=/mnt/oniout
exec > $O/check-pickerfocus.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
picker() { pgrep -f "[q]s .*browser-picker/shell.qml" >/dev/null; }
pkill -f "[b]rowser-picker/shell.qml"; sleep 1
ws0=$(as hyprctl activeworkspace -j | jq .id)
as hyprctl eval 'hl.dispatch(hl.dsp.focus({ workspace = "empty" }))' >/dev/null; sleep 1
cat > /tmp/pf-win.py <<'PY'
import gi
gi.require_version("Gtk", "4.0")
from gi.repository import GLib, Gtk
GLib.set_prgname("org.oniblue.pickerfocus")
w = Gtk.Window(title="Under the mouse"); w.present(); GLib.MainLoop().run()
PY
as python3 /tmp/pf-win.py & sleep 2.5
# The mouse in a corner of that window, far from the picker in the middle
as hyprctl eval 'hl.dispatch(hl.dsp.cursor.move({ x = 40, y = 120 }))' >/dev/null; sleep 0.5
echo "cursor: $(as hyprctl cursorpos)"
# Escape (closes it) and Return (opens the picked browser, which closes it); the link opened
# the way an app opens one (xdg-open), with the mouse left where it was
for key in Escape Return; do
    as sh -c 'xdg-open https://example.org >/tmp/pf-picker.log 2>&1 &'
    for i in $(seq 1 20); do picker && break; sleep 0.3; done; sleep 1.5
    ok "the picker opened ($key test)" "picker"
    as timeout 30 grim $O/pickerfocus-$key.png
    as hyprctl eval 'hl.dispatch(hl.dsp.cursor.move({ x = 40, y = 120 }))' >/dev/null
    python3 /mnt/oniout/press.py ${key,,}; sleep 1.5
    ok "$key reaches the picker with the mouse elsewhere (it closed)" "! picker"
done
# Super+B (the picker's own key, a Hyprland bind), the mouse over another window
python3 /mnt/oniout/press.py super+b
for i in $(seq 1 20); do picker && break; sleep 0.3; done; sleep 1.5
ok "the picker opened (Super+B)" "picker"
as timeout 30 grim $O/pickerfocus-superb.png
python3 /mnt/oniout/press.py esc; sleep 1.5
ok "Escape reaches it after Super+B (it closed)" "! picker"
pkill -f "[b]rowser-picker/shell.qml"; sleep 0.5

# Something asks Hyprland to focus the window below while the picker is up (what happened
# on hardware, 2026-12-04): the picker keeps the keyboard
python3 /mnt/oniout/press.py super+b
for i in $(seq 1 20); do picker && break; sleep 0.3; done; sleep 1.5
ok "the picker opened (focus taken away)" "picker"
as hyprctl eval 'hl.dispatch(hl.dsp.focus({ window = "class:org.oniblue.pickerfocus" }))' >/dev/null; sleep 0.5
echo "focused after the request: $(as hyprctl activewindow -j | jq -r .class)"
python3 /mnt/oniout/press.py esc; sleep 1.5
ok "Escape reaches it after a focus request for the window below (it closed)" "! picker"
pkill -f "[b]rowser-picker/shell.qml"; sleep 0.5

# A click outside the picker still closes it (its setting, on by default)
as sh -c 'xdg-open https://example.org >/tmp/pf-picker.log 2>&1 &'
for i in $(seq 1 20); do picker && break; sleep 0.3; done; sleep 1.5
SW=$(as hyprctl monitors -j | jq '.[0].width'); SH=$(as hyprctl monitors -j | jq '.[0].height')
python3 /mnt/oniout/click.py 40 120 $SW $SH; sleep 1.5
ok "a click outside closes it" "! picker"
pkill -f "[b]rowser-picker/shell.qml"; sleep 0.5

# The mouse really moves (over the window under it) after the picker opened, as a hand does
as sh -c 'xdg-open https://example.org >/tmp/pf-picker.log 2>&1 &'
for i in $(seq 1 20); do picker && break; sleep 0.3; done; sleep 1.5
ok "the picker opened (mouse moves)" "picker"
python3 /mnt/oniout/mouse.py move 80 60
echo "cursor after the move: $(as hyprctl cursorpos)"
python3 /mnt/oniout/press.py esc; sleep 1.5
ok "Escape reaches it after the mouse moved over another window (it closed)" "! picker"

# Two screens: you work on the second one (a headless output here), the picker must open
# there and take the keyboard
as hyprctl output create headless ONI-TEST >/dev/null; sleep 2
echo "monitors: $(as hyprctl monitors -j | jq -c '[.[] | {name, x, width, focused}]')"
HX=$(as hyprctl monitors -j | jq '.[] | select(.name == "ONI-TEST") | .x')
as hyprctl eval 'hl.dispatch(hl.dsp.focus({ monitor = "ONI-TEST" }))' >/dev/null
as hyprctl eval "hl.dispatch(hl.dsp.cursor.move({ x = $((HX + 40)), y = 120 }))" >/dev/null; sleep 1
echo "focused: $(as hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')"
as sh -c 'xdg-open https://example.org >/tmp/pf-picker.log 2>&1 &'
for i in $(seq 1 20); do picker && break; sleep 0.3; done; sleep 1.5
ok "the picker opened (two screens)" "picker"
echo "picker on: $(as hyprctl layers -j | jq -r 'to_entries[] | select([.value.levels[][] | .namespace] | index("oni-browser-picker")) | .key')"
ok "the picker opens on the screen you work on" "as hyprctl layers -j | jq -e '.\"ONI-TEST\".levels[][] | select(.namespace == \"oni-browser-picker\")'"
python3 /mnt/oniout/press.py esc; sleep 1.5
ok "Escape reaches it with two screens (it closed)" "! picker"
as hyprctl output remove ONI-TEST >/dev/null; sleep 1

pkill -f "[b]rowser-picker/shell.qml"; pkill -f "[p]f-win.py"; as flatpak kill org.gnome.Epiphany 2>/dev/null; sleep 1
as hyprctl eval "hl.dispatch(hl.dsp.focus({ workspace = $ws0 }))" >/dev/null 2>&1
tail -3 /tmp/pf-picker.log
echo "passed $P, failed $F"
