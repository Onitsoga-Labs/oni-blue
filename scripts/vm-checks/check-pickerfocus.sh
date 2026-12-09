#!/bin/bash
# Test VM only (account oni/oni). The browser picker takes the keyboard when it opens, even
# when the mouse is over another window and not over the picker (owner, 2026-12-03): any
# key works at once. And it closes only from inside, a choice, the close button or Escape
# (owner, 2026-12-07): never by itself, a click outside, or something else taking the
# keyboard. Escape comes from a real (uinput) keyboard. Run by scripts/vm-checks/run.sh pickerfocus.
O=/mnt/oniout
exec > $O/check-pickerfocus.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
picker() { pgrep -f "[q]s .*browser-picker/shell.qml" >/dev/null; }
pickers() { pgrep -fc "[q]s .*browser-picker/shell.qml"; }
up() { for i in $(seq 1 20); do picker && break; sleep 0.3; done; sleep 1.5; }   # wait for it, then a moment
link() { as sh -c "xdg-open ${1:-https://example.org} >/tmp/pf-picker.log 2>&1 &"; up; }
esc() { python3 $O/press.py esc; sleep 1.5; }
clean() { pkill -f "[b]rowser-picker/shell.qml"; sleep 0.5; }
mouse() { as hyprctl eval "hl.dispatch(hl.dsp.cursor.move({ x = $1, y = $2 }))" >/dev/null; }
T0=$(date '+%F %T')
clean; sleep 0.5
ws0=$(as hyprctl activeworkspace -j | jq .id)
as hyprctl eval 'hl.dispatch(hl.dsp.focus({ workspace = "empty" }))' >/dev/null; sleep 1
wsA=$(as hyprctl activeworkspace -j | jq .id)
# A window under the mouse. SIGUSR1 opens its menu (a popover, which takes a grab the
# way any app's menu does)
cat > /tmp/pf-win.py <<'PY'
import signal, sys
import gi
gi.require_version("Gtk", "4.0")
from gi.repository import GLib, Gtk
GLib.set_prgname(sys.argv[1] if len(sys.argv) > 1 else "org.oniblue.pickerfocus")
w = Gtk.Window(title="Under the mouse")
pop = Gtk.Popover(child=Gtk.Label(label="A menu"))
b = Gtk.MenuButton(label="Menu", popover=pop)
w.set_child(b); w.present()
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGUSR1, lambda: pop.popup() or True)
GLib.MainLoop().run()
PY
as python3 /tmp/pf-win.py & sleep 2.5
# The mouse in a corner of that window, far from the picker in the middle
mouse 40 120; sleep 0.5
echo "cursor: $(as hyprctl cursorpos)"
SW=$(as hyprctl monitors -j | jq '.[0].width'); SH=$(as hyprctl monitors -j | jq '.[0].height')

# Escape (closes it) and Return (opens the picked browser, which closes it); the link opened
# the way an app opens one (xdg-open), with the mouse left where it was
for key in Escape Return; do
    link
    ok "the picker opened ($key test)" "picker"
    as timeout 30 grim $O/pickerfocus-$key.png
    mouse 40 120
    python3 $O/press.py ${key,,}; sleep 1.5
    ok "$key reaches the picker with the mouse elsewhere (it closed)" "! picker"
done
# Super+B (the picker's own key, a Hyprland bind), the mouse over another window
python3 $O/press.py super+b; up
ok "the picker opened (Super+B)" "picker"
as timeout 30 grim $O/pickerfocus-superb.png
esc
ok "Escape reaches it after Super+B (it closed)" "! picker"
clean

# It stays up by itself (owner, 2026-12-07: it "pops up and disappears right away",
# "sometimes it doesn't even show up"). Hyprland ended the picker's grab when its keyboard
# mode turned Exclusive just after it mapped, on some opens, and a cleared grab closed it.
stayed=0
for n in $(seq 1 12); do
    link
    picker && stayed=$((stayed + 1)) || echo "open $n: gone by itself"
    esc; clean
done
echo "stayed up by itself: $stayed of 12"
ok "it stays up by itself, every open (12 of 12)" "[ $stayed = 12 ]"

# Something asks Hyprland to focus the window below while the picker is up (what happened
# on hardware, 2026-12-04): the picker keeps the keyboard
python3 $O/press.py super+b; up
ok "the picker opened (focus taken away)" "picker"
as hyprctl eval 'hl.dispatch(hl.dsp.focus({ window = "class:org.oniblue.pickerfocus" }))' >/dev/null; sleep 0.5
echo "focused after the request: $(as hyprctl activewindow -j | jq -r .class)"
esc
ok "Escape reaches it after a focus request for the window below (it closed)" "! picker"
clean

# A click outside leaves it up (owner, 2026-12-07), and the keys still reach it
link
python3 $O/click.py 40 120 $SW $SH; sleep 1.5
ok "a click outside leaves it up" "picker"
python3 $O/click.py 40 120 $SW $SH double; sleep 1.5
ok "a double click outside leaves it up" "picker"
esc
ok "Escape reaches it after clicks outside (it closed)" "! picker"
clean

# A notification while it's up
link
as notify-send "Picker check" "A notification while the picker is up"; sleep 2
ok "a notification leaves it up" "picker"
esc
ok "Escape reaches it after a notification (it closed)" "! picker"
clean

# The window under it opens a menu (a popover with a grab)
link
pkill -USR1 -xf "python3 /tmp/pf-win.py"; sleep 1.5   # the window itself, not sudo
ok "a menu opening in another app leaves it up" "picker"
esc
ok "Escape reaches it after another app's menu (it closed)" "! picker"
clean

# DMS's launcher opens while it's up (a layer that takes the keyboard)
link
as dms ipc call spotlight toggle >/dev/null; sleep 1.5
ok "DMS's launcher opening leaves it up" "picker"
as timeout 30 grim $O/pickerfocus-launcher.png
esc
ok "Escape reaches it after DMS's launcher opened (it closed)" "! picker"
as dms ipc call spotlight close >/dev/null; sleep 0.5; clean

# The only window on a workspace closes while it's up (an app that opened a link and quit):
# Hyprland refocuses under the mouse, which ended the grab
as hyprctl eval 'hl.dispatch(hl.dsp.focus({ workspace = "empty" }))' >/dev/null; sleep 1
as python3 /tmp/pf-win.py org.oniblue.pickerfocus2 & sleep 2.5
mouse 40 120; sleep 0.3
link
pkill -f "[p]f-win.py org.oniblue.pickerfocus2"; sleep 1.5
ok "a window closing under the mouse leaves it up" "picker"
esc
ok "Escape reaches it after a window closed (it closed)" "! picker"
clean
as hyprctl eval "hl.dispatch(hl.dsp.focus({ workspace = $wsA }))" >/dev/null; sleep 1
mouse 40 120

# One picker at a time: Super+B again leaves the open one up and opens no second one
python3 $O/press.py super+b; up
pid1=$(pgrep -f "[q]s .*browser-picker/shell.qml")
python3 $O/press.py super+b; sleep 2.5
ok "Super+B again opens no second picker" "[ \$(pickers) = 1 ]"
ok "and the open one stays up" "[ \"\$(pgrep -f '[q]s .*browser-picker/shell.qml')\" = '$pid1' ]"
# A link while it's up waits its turn: it asks after the open one closes, never lost
as sh -c 'xdg-open https://example.org/2 >/tmp/pf-picker2.log 2>&1 &'; sleep 2.5
ok "a link while it's up opens no second picker at once" "[ \$(pickers) = 1 ]"
esc; up
ok "the link asks once the first one closed" "picker && [ \"\$(pgrep -f '[q]s .*browser-picker/shell.qml')\" != '$pid1' ]"
esc
ok "Escape closes that one too" "! picker"
clean

# The close button (top right) closes it: where it is, from the picker's layer
link
L=$(as hyprctl layers -j | jq -c '[.. | objects | select(.namespace? == "oni-browser-picker")][0]')
MS=$(as hyprctl monitors -j | jq '.[0].scale')
echo "picker layer: $L, scale $MS"
read -r CX CY LW LH < <(jq -r '"\(.x + .w - 32 - 24) \(.y + 32 + 24) \(.w) \(.h)"' <<<"$L")
python3 $O/click.py $CX $CY "$(jq -n "$SW / $MS")" "$(jq -n "$SH / $MS")"; sleep 1.5
ok "the close button closes it" "! picker"
clean

# The mouse really moves (over the window under it) after the picker opened, as a hand does
link
ok "the picker opened (mouse moves)" "picker"
python3 $O/mouse.py move 80 60
echo "cursor after the move: $(as hyprctl cursorpos)"
esc
ok "Escape reaches it after the mouse moved over another window (it closed)" "! picker"

# Two screens: you work on the second one (a headless output here), the picker must open
# there and take the keyboard
# Placed right of every screen: on a big VM screen (VM_RES=2560x1600) "auto" put it at
# x=1280 with scale 2, inside the first screen, where the mouse can't reach it alone
as hyprctl output create headless ONI-TEST >/dev/null; sleep 2
HX=$(as hyprctl monitors -j | jq '[.[] | select(.name != "ONI-TEST") | .x + .width / .scale] | max | floor')
as hyprctl eval "hl.monitor({ output = \"ONI-TEST\", mode = \"1920x1080\", position = \"${HX}x0\", scale = 1 })" >/dev/null; sleep 1
echo "monitors: $(as hyprctl monitors -j | jq -c '[.[] | {name, x, width, scale, focused}]')"
as hyprctl eval 'hl.dispatch(hl.dsp.focus({ monitor = "ONI-TEST" }))' >/dev/null
mouse $((HX + 40)) 120; sleep 1
echo "focused: $(as hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')"
link
ok "the picker opened (two screens)" "picker"
echo "picker on: $(as hyprctl layers -j | jq -r 'to_entries[] | select([.value.levels[][] | .namespace] | index("oni-browser-picker")) | .key')"
ok "the picker opens on the screen you work on" "as hyprctl layers -j | jq -e '.\"ONI-TEST\".levels[][] | select(.namespace == \"oni-browser-picker\")'"
esc
ok "Escape reaches it with two screens (it closed)" "! picker"
as hyprctl output remove ONI-TEST >/dev/null; sleep 1

clean; pkill -f "[p]f-win.py"; as flatpak kill org.gnome.Epiphany 2>/dev/null; sleep 1
as hyprctl eval "hl.dispatch(hl.dsp.focus({ workspace = $ws0 }))" >/dev/null 2>&1
tail -3 /tmp/pf-picker.log
# What opened and closed each picker, and why (the picker's own log)
echo "-- journalctl -t oni-browser-picker"
journalctl -q -t oni-browser-picker --since "$T0" --no-pager -o short-precise | grep -v 'Launching config\|Shell ID\|Saving logs\|Configuration loaded' | tail -150
echo "passed $P, failed $F"
