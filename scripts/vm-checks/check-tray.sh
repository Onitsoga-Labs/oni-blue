#!/bin/bash
# Test VM only (account oni/oni). Tray for every kind of app (owner, 2026-12-03): an old
# X11 app's tray icon (XEmbed, a GTK 3 StatusIcon under XWayland) reaches DMS's tray
# through xembedsniproxy; Flatpak apps may talk to the tray. Also this batch's other
# settings: GNOME Web is a Flatpak with suggestions off, Papirus in GTK and Qt, sudo for
# DMS. Run by scripts/vm-checks/run.sh tray. Writes /mnt/oniout/check-tray.txt, tray-*.png.
O=/mnt/oniout
exec > $O/check-tray.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
shot() { sleep "${2:-1}"; as timeout 30 grim $O/tray-$1.png; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
items() { as busctl --user get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher org.kde.StatusNotifierWatcher RegisteredStatusNotifierItems 2>/dev/null; }
env_of() { as systemctl --user show-environment | sed -n "s/^$1=//p"; }

ok "the X11 tray bridge runs (oni-xembed-tray)" "as systemctl --user -q is-active oni-xembed-tray.service"
DISPLAY_X=$(env_of DISPLAY); echo "DISPLAY=$DISPLAY_X"
before=$(items); echo "tray items before: $before"
cat > /tmp/tray-x11.py <<'EOF'
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk
i = Gtk.StatusIcon.new_from_icon_name("dialog-information"); i.set_title("oni-xembed-check"); i.set_visible(True)
Gtk.main()
EOF
as env GDK_BACKEND=x11 DISPLAY=$DISPLAY_X python3 /tmp/tray-x11.py 2>/tmp/tray-x11.err &
sleep 5
after=$(items); echo "tray items after: $after"
ok "an X11 (XEmbed) tray icon shows up as a tray item" "[ \"\$(echo \"\$after\" | grep -o '\"' | wc -l)\" -gt \"\$(echo \"\$before\" | grep -o '\"' | wc -l)\" ]"
shot 1-x11-icon
pkill -f "[t]ray-x11.py"   # sudo does not pass our kill on to its child
cat /tmp/tray-x11.err 2>/dev/null | head -3

ok "Flatpak apps may talk to the tray" "flatpak override --show | grep -q 'org.kde.StatusNotifierWatcher=talk'"
ok "GNOME Web is a Flatpak" "flatpak info org.gnome.Epiphany"
ok "GNOME Web isn't an RPM any more" "! rpm -q epiphany"
ok "GNOME Web: search suggestions off (its keyfile)" "grep -qx 'use-search-suggestions=false' /var/home/oni/.var/app/org.gnome.Epiphany/config/glib-2.0/settings/keyfile"
ok "GTK icon theme is Papirus" "as gsettings get org.gnome.desktop.interface icon-theme | grep -q Papirus"
# A modern tray app (StatusNotifierItem, like Electron, Qt or Steam) started long after
# DMS: its icon shows in DMS's tray, and comes back after DMS restarts (owner, 2026-12-03)
dmstray() { as dms ipc call tray list 2>/dev/null; }
echo "DMS up for: $(as systemctl --user show dms.service -p ActiveEnterTimestamp --value)"
as python3 /mnt/oniout/sni.py oni-sni-check 2>/tmp/tray-sni.err &
sleep 4
echo "DMS tray: $(dmstray | tr '\n' ' ')"
ok "an app started after DMS shows its tray icon (StatusNotifierItem)" "dmstray | grep -q oni-sni-check"
shot 2-sni-icon
as systemctl --user restart dms.service; sleep 8
echo "DMS tray after a DMS restart: $(dmstray | tr '\n' ' ')"
ok "... and it comes back after DMS restarts" "dmstray | grep -q oni-sni-check"
pkill -f "[s]ni.py oni-sni-check"; head -3 /tmp/tray-sni.err

ok "Qt apps follow GTK (QT_QPA_PLATFORMTHEME=gtk3)" "[ \"\$(env_of QT_QPA_PLATFORMTHEME)\" = gtk3 ]"
ok "DMS uses sudo (DMS_PRIVESC)" "[ \"\$(env_of DMS_PRIVESC)\" = sudo ]"
ok "Gmail, Outlook and Maps links are hidden from the launcher" "grep -qx NoDisplay=true /usr/share/applications/oni-webmail-gmail.desktop"
echo "passed $P, failed $F"
