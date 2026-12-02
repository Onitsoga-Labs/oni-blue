#!/bin/bash
# Test VM only. Fonts (ONI-183), Mail and Maps (ONI-155), memory reserve (ONI-133).
# Run as root in the VM while oni is logged in. Writes check-round.txt and round-*.png.
O=/mnt/oniout; R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)"); SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni XDG_CURRENT_DESKTOP=Hyprland "$@"; }
exec > $O/check-round.txt 2>&1
ok() { if [ "$2" = "$3" ]; then echo "PASS $1 ($2)"; else echo "FAIL $1: got '$2', want '$3'"; fi; }
fm() { fc-match -f '%{family[0]}' "$1"; }
ok "sans-serif" "$(fm sans-serif)" "Atkinson Hyperlegible Next"
ok "monospace" "$(fm monospace)" "Atkinson Hyperlegible Mono"
ok "Plex Light file" "$(fc-match -f '%{file}' 'IBM Plex Sans Light' | xargs basename)" "IBMPlexSans-Light.otf"
for l in ru ar he ja; do echo "INFO lang=$l -> $(fm "sans-serif:lang=$l")"; done
ok "GTK font" "$(as gsettings get org.gnome.desktop.interface font-name)" "'Atkinson Hyperlegible Next 11'"
ok "GTK mono" "$(as gsettings get org.gnome.desktop.interface monospace-font-name)" "'Atkinson Hyperlegible Mono 11'"
S=/var/home/oni/.config/dms/settings.json
ok "DMS font" "$(jq -r .fontFamily $S)" "Atkinson Hyperlegible Next"
ok "DMS mono" "$(jq -r .monoFontFamily $S)" "Atkinson Hyperlegible Mono"
ok "DMS display" "$(jq -r .displayFontFamily $S)" "IBM Plex Sans Light"
ok "Ghostty font" "$(grep -m1 '^font-family' /var/home/oni/.config/ghostty/config)" 'font-family = "Atkinson Hyperlegible Mono"'
ok "min_free_kbytes" "$(sysctl -n vm.min_free_kbytes)" "16384"
ok "mailto default" "$(as xdg-mime query default x-scheme-handler/mailto)" "oni-web-ask.desktop"
ok "geo default" "$(as xdg-mime query default x-scheme-handler/geo)" "oni-web-ask.desktop"
ok "gmail address" "$(/usr/libexec/oni-blue/web-handler --print gmail 'mailto:a@example.org?subject=Hi')" "https://mail.google.com/mail/?extsrc=mailto&url=mailto%3Aa%40example.org%3Fsubject%3DHi"
for d in oni-webmail-gmail oni-webmail-outlook oni-webmaps-osm oni-web-ask; do
    desktop-file-validate /usr/share/applications/$d.desktop && echo "PASS $d.desktop valid" || echo "FAIL $d.desktop"
done
echo "INFO DMS handlers for mailto: $(as dms ipc call apps handlers x-scheme-handler/mailto 2>&1 | head -3 | tr '\n' ' ')"
echo "INFO locale.conf: $(cat /etc/locale.conf)"
echo "INFO android: $(as oni-android status 2>&1 | head -1)"
# A terminal (prompt icons) and a window with Cyrillic, Greek, Arabic and Hebrew
as ghostty >/dev/null 2>&1 & G=$!; sleep 6
cat > /tmp/roundwin.py <<'PY'
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk
w = Gtk.Window(title="Fonts check")
b = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6, margin=24)
for t in ["Atkinson Hyperlegible: Il1 O0 rn m", "Русский текст, Ελληνικά", "العربية نص", "עברית טקסט", "日本語のテキスト", "Tiếng Việt, Esperanto ĉ ĝ ŝ"]:
    b.add(Gtk.Label(label=t))
w.add(b); w.set_default_size(520, 300)
w.connect("destroy", Gtk.main_quit); w.show_all(); Gtk.main()
PY
chmod 644 /tmp/roundwin.py
as python3 /tmp/roundwin.py & P=$!; sleep 6
as timeout 30 grim $O/round-desktop.png && echo "PASS screenshot round-desktop.png"
kill $P $G 2>/dev/null; pkill -u oni -f "roundwin.py" 2>/dev/null
echo DONE
