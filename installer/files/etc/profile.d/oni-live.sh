# Live installer only: tty1's automatic login (getty@tty1 drop-in) starts Hyprland
# through uwsm. Logging out of the desktop logs in and starts it again.
if [ "$(id -un)" = liveuser ] && [ "$(tty)" = /dev/tty1 ] && uwsm check may-start >/dev/null 2>&1; then
    exec uwsm start -e -D Hyprland hyprland.desktop
fi
