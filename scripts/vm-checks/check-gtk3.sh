#!/bin/bash
# ONI-159 VM check. Run as root in the VM (account oni/oni, logged in): sh /mnt/oniout/check-gtk3.sh
# Writes check-gtk3.txt and grim screenshots gtk3-dark.png / gtk3-light.png next to it.
O=/mnt/oniout; R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)"); SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
gt() { as gsettings get org.gnome.desktop.interface "$1"; }
M0=$(as dms ipc call theme getMode)   # the person's light or dark, put back at the end
cat > /tmp/gtk3win.py <<'PY'
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk
w = Gtk.Window(title="GTK3 check")
b = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8, margin=24)
b.add(Gtk.Label(label="GTK 3 test window"))
b.add(Gtk.Entry(text="text field"))
b.add(Gtk.Button(label="Button"))
b.add(Gtk.CheckButton(label="Check"))
w.add(b); w.set_default_size(360, 220)
w.connect("destroy", Gtk.main_quit); w.show_all(); Gtk.main()
PY
chmod 644 /tmp/gtk3win.py
shot() { # $1 = dark|light
  as dms ipc call theme "$1"; sleep 8        # DMS runs matugen, then switches gtk-theme
  echo "--- $1: gtk-theme=$(gt gtk-theme) color-scheme=$(gt color-scheme)"
  as python3 /tmp/gtk3win.py & P1=$!
  if command -v virt-manager >/dev/null; then as virt-manager --no-fork & P2=$!; fi
  sleep 8
  as timeout 30 grim $O/gtk3-$1.png
  kill $P1 $P2 2>/dev/null; pkill -u oni -f "virt-manager|gtk3win.py" 2>/dev/null; sleep 1
}
{
echo "== ONI-159 GTK3 dark and light $(date -Is)"
rpm -q adw-gtk3-theme
echo "system default gtk-theme: $(XDG_RUNTIME_DIR= gsettings get org.gnome.desktop.interface gtk-theme 2>&1)"
echo "user gtk-theme at start: $(gt gtk-theme)"
echo "-- ONI-167 first login: DMS's GTK colors applied once"
H=/var/home/oni
systemctl --user -M oni@ status oni-gtk-first-apply.service --no-pager 2>&1 | head -6
as journalctl --user -u oni-gtk-first-apply.service --no-pager -b | tail -6
[ ! -e $H/.local/state/oni-blue/gtk-apply-pending ] && echo "PASS marker removed" || echo "FAIL marker still there"
grep -qs dank-colors $H/.config/gtk-3.0/gtk.css $H/.config/gtk-4.0/gtk.css && echo "PASS gtk.css imports dank-colors" || echo "FAIL no dank-colors import"
[ -f $H/.local/share/themes/adw-gtk3/.dms-copy ] && [ -f $H/.local/share/themes/adw-gtk3-dark/.dms-copy ] && echo "PASS DMS's adw-gtk3 copies" || echo "FAIL no DMS adw-gtk3 copies"
ls -la $H/.config/gtk-3.0 $H/.local/share/themes 2>&1 | head -20
shot dark
D=$(gt gtk-theme)
shot light
L=$(gt gtk-theme)
shot dark          # switching back, no logout
D2=$(gt gtk-theme)
echo "== results"
[ "$D" = "'adw-gtk3-dark'" ] && echo "PASS dark -> adw-gtk3-dark" || echo "FAIL dark gave $D"
[ "$L" = "'adw-gtk3'" ]      && echo "PASS light -> adw-gtk3" || echo "FAIL light gave $L"
[ "$D2" = "'adw-gtk3-dark'" ] && echo "PASS back to dark" || echo "FAIL back to dark gave $D2"
echo "-- user's own theme stays: set Adwaita-dark-ish choice, toggle, expect unchanged"
as gsettings set org.gnome.desktop.interface gtk-theme Adwaita
as dms ipc call theme light; sleep 8; as dms ipc call theme dark; sleep 8
U=$(gt gtk-theme); [ "$U" = "'Adwaita'" ] && echo "PASS own theme kept" || echo "FAIL own theme replaced: $U"
as gsettings reset org.gnome.desktop.interface gtk-theme
as dms ipc call theme "${M0:-dark}"; sleep 6
echo "mode put back: $M0"
echo "after reset: $(gt gtk-theme)"
echo "-- rpm -V dms dms-cli dux-qt-runtime quickshell"; rpm -V dms dms-cli dux-qt-runtime quickshell
echo "-- look at gtk3-dark.png and gtk3-light.png: dark window must be dark, light must be light"
echo GTK3-DONE
} > $O/check-gtk3.txt 2>&1
