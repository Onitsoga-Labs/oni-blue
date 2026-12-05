#!/bin/bash
# Oni Blue health check: the parts you need to log in and use the desktop.
# A failure here on 3 boots in a row rolls back to the previous version.
set -eu
fail() { echo "ONI BLUE health check: $*" >&2; exit 1; }
for b in /usr/bin/Hyprland /usr/bin/dms /usr/bin/qs /usr/bin/greetd /usr/bin/dms-greeter /usr/bin/flatpak; do
    [ -x "$b" ] || fail "$b is missing"
done
[ -f /usr/share/wayland-sessions/hyprland-uwsm.desktop ] || fail "the Hyprland session is missing"
systemctl is-enabled --quiet greetd.service || fail "the login screen (greetd) is not enabled"
grep -q dms-greeter /etc/greetd/config.toml 2>/dev/null || fail "the login screen doesn't start DMS's greeter"
for u in dbus-broker.service systemd-logind.service; do
    if systemctl is-failed --quiet "$u"; then fail "$u failed"; fi
done
echo "ONI BLUE health check passed"
