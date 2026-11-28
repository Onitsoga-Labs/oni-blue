#!/bin/bash
# Oni Blue health check: the parts you need to log in and use the desktop.
# A failure here on 3 boots in a row rolls back to the previous version.
set -eu
fail() { echo "Oni Blue health check: $*" >&2; exit 1; }
for b in /usr/bin/Hyprland /usr/bin/dms /usr/bin/qs /usr/sbin/gdm /usr/bin/gnome-shell /usr/bin/flatpak; do
    [ -x "$b" ] || fail "$b is missing"
done
[ -f /usr/share/wayland-sessions/hyprland-uwsm.desktop ] || fail "the Hyprland session is missing"
systemctl is-enabled --quiet gdm.service || fail "the login screen is not enabled"
for u in dbus-broker.service systemd-logind.service; do
    if systemctl is-failed --quiet "$u"; then fail "$u failed"; fi
done
echo "Oni Blue health check passed"
