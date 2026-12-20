#!/bin/bash
# Test VM only (account oni/oni). Tray icons bring an open app's window to you (owner,
# 2026-12-20): the Bring apps forward plugin (oniNotifyFocus) and its helper tray-focus.
# A test app with a window and a tray icon that, like many real ones, does nothing on a
# click while its window is open. Run by scripts/vm-checks/run.sh trayfocus.
# Writes /mnt/oniout/check-trayfocus.txt and trayfocus-*.png.
O=/mnt/oniout
exec > $O/check-trayfocus.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
shot() { sleep "${2:-1}"; as timeout 30 grim $O/trayfocus-$1.png; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
ws() { as hyprctl eval "hl.dispatch(hl.dsp.focus({ workspace = \"$1\" }))" >/dev/null; sleep 1; }
active() { as hyprctl -j activewindow | jq -r '.class // ""'; }
here() { as hyprctl -j activeworkspace | jq -r .name; }
probe_ws() { as hyprctl -j clients | jq -r '.[] | select(.class == "org.oni.TrayProbe") | .workspace.name'; }
# What DMS's tray does on a click: Activate on the icon (any caller; the helper watches the bus)
click_icon() { as busctl --user call "$BUS" /StatusNotifierItem org.kde.StatusNotifierItem Activate ii 0 0; sleep 2; }

ok "the plugin is on for new accounts" "jq -e '.oniNotifyFocus.enabled == true' /etc/skel/.config/dms/plugin_settings.json"
ok "its helper runs under DMS" "pgrep -u oni -f '^/usr/bin/python3 -I /usr/libexec/oni-blue/tray-focus$'"
ok "the helper's rules (selftest)" "python3 -I /usr/libexec/oni-blue/tray-focus --selftest"

cat > /tmp/trayprobe.py <<'EOF'
# A window and a tray icon; Activate does nothing (like many apps while their window is open)
import sys, gi
gi.require_version("Gtk", "4.0")
from gi.repository import Gio, GLib, Gtk
XML = """<node><interface name="org.kde.StatusNotifierItem">
<property name="Category" type="s" access="read"/><property name="Id" type="s" access="read"/>
<property name="Title" type="s" access="read"/><property name="Status" type="s" access="read"/>
<property name="IconName" type="s" access="read"/>
<method name="Activate"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
</interface></node>"""
props = {"Category": "ApplicationStatus", "Id": "trayprobe", "Title": "Tray probe", "Status": "Active", "IconName": "dialog-information"}
app = Gtk.Application(application_id="org.oni.TrayProbe")
def activate(a):
    w = Gtk.ApplicationWindow(application=a, title="Tray probe"); w.set_default_size(500, 300); w.present()
    bus = a.get_dbus_connection()
    bus.register_object("/StatusNotifierItem", Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0],
                        lambda *x: x[-1].return_value(None), lambda c, s, p, i, n: GLib.Variant("s", props[n]), None)
    bus.call("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher",
             "RegisterStatusNotifierItem", GLib.Variant("(s)", (bus.get_unique_name(),)), None, 0, -1, None, None)
    print(bus.get_unique_name(), flush=True)
app.connect("activate", activate)
app.run([])
EOF
ws0=$(here)
ws 7
as systemd-run --user --collect --quiet --unit=oni-trayprobe python3 /tmp/trayprobe.py
sleep 4
BUS=$(as journalctl --user -u oni-trayprobe -o cat -n 5 | grep -m1 '^:1\.')
echo "probe on the bus as $BUS, its window on workspace $(probe_ws)"
ok "the test app's window opened on workspace 7" "[ \"\$(probe_ws)\" = 7 ]"
ok "its tray icon is in the tray" "as busctl --user get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher org.kde.StatusNotifierWatcher RegisteredStatusNotifierItems | grep -q '$BUS'"
ok "the helper picks its window" "[ -n \"\$(as python3 -I /usr/libexec/oni-blue/tray-focus --pick $BUS /StatusNotifierItem)\" ] || [ \"\$(active)\" = org.oni.TrayProbe ]"

ws 2
ok "on another workspace, something else in front" "[ \"\$(here)\" = 2 ] && [ \"\$(active)\" != org.oni.TrayProbe ]"
click_icon
ok "a click on its tray icon takes you to its window" "[ \"\$(active)\" = org.oni.TrayProbe ] && [ \"\$(here)\" = 7 ]"
shot 1-after-click
click_icon
ok "a second click while it's in front leaves it there" "[ \"\$(active)\" = org.oni.TrayProbe ] && [ \"\$(here)\" = 7 ]"

# Started from a terminal: the app's own window, never the terminal's
as systemctl --user stop oni-trayprobe; sleep 1
ws 3
TERM_APP=$(command -v kitty >/dev/null && echo "kitty --class oni-trayterm" || echo "ghostty --class=oni.trayterm -e")
as systemd-run --user --collect --quiet --unit=oni-trayterm $TERM_APP sh -c 'python3 /tmp/trayprobe.py > /tmp/trayprobe.bus; sleep 600'
sleep 6
BUS=$(cat /tmp/trayprobe.bus 2>/dev/null | head -1)
echo "probe from a terminal: $BUS; windows: $(as hyprctl -j clients | jq -c '[.[] | select(.workspace.name == "3") | .class]')"
ws 2
click_icon
ok "started from a terminal: the click picks the app's window, not the terminal" "[ \"\$(active)\" = org.oni.TrayProbe ] && [ \"\$(here)\" = 3 ]"
as systemctl --user stop oni-trayterm; pkill -f '[t]rayprobe.py'; sleep 1

# Hidden to the tray: no window, so nothing moves
ws 2
cat > /tmp/traynowin.py <<'EOF'
import gi
from gi.repository import Gio, GLib
XML = """<node><interface name="org.kde.StatusNotifierItem"><property name="Id" type="s" access="read"/>
<method name="Activate"><arg type="i" direction="in"/><arg type="i" direction="in"/></method></interface></node>"""
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
bus.register_object("/StatusNotifierItem", Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0],
                    lambda *x: x[-1].return_value(None), lambda *x: GLib.Variant("s", "nowin-probe"), None)
bus.call_sync("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher",
              "RegisterStatusNotifierItem", GLib.Variant("(s)", (bus.get_unique_name(),)), None, 0, -1, None)
print(bus.get_unique_name(), flush=True)
GLib.MainLoop().run()
EOF
as systemd-run --user --collect --quiet --unit=oni-traynowin python3 /tmp/traynowin.py; sleep 2
BUS=$(as journalctl --user -u oni-traynowin -o cat -n 5 | grep -m1 '^:1\.')
before=$(as hyprctl -j activewindow | jq -r .address)
click_icon
ok "an app with no window open: nothing moves" "[ \"\$(here)\" = 2 ] && [ \"\$(as hyprctl -j activewindow | jq -r .address)\" = '$before' ]"

as systemctl --user stop oni-traynowin oni-trayterm oni-trayprobe 2>/dev/null
pkill -f '[t]rayprobe.py'
ok "no QML errors from the plugin" "! journalctl _UID=1000 --since '-5 min' -o cat | grep -i 'oniNotifyFocus' | grep -i 'error\|warn'"
ws "${ws0:-1}"
echo "pass $P  fail $F"
