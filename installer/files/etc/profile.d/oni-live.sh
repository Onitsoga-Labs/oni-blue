# Live installer only: tty1's automatic login (getty@tty1 drop-in) starts Hyprland
# through uwsm, showing "Starting Oni Blue..." meanwhile. Never a bare prompt.
#
# No `uwsm check may-start` and no wait for graphical.target (-g -1): that check waits
# for the whole boot to finish and quietly said no on some laptops. Hyprland only needs
# the boot splash gone, and it is: getty@tty1 runs after plymouth-quit-wait.
if [ "$(id -un)" = liveuser ] && [ "$(tty)" = /dev/tty1 ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then
    oni_log="${XDG_RUNTIME_DIR:-/tmp}/oni-live-session.log"
    oni_fails=0
    while [ "$oni_fails" -lt 3 ]; do
        clear
        printf '\n\n\n      Starting Oni Blue...\n'
        oni_t0=$(date +%s)
        uwsm start -g -1 -e -D Hyprland hyprland.desktop >>"$oni_log" 2>&1
        # A desktop that ran a while was closed on purpose: start it again.
        # One that stopped within 30 s failed.
        if [ $(( $(date +%s) - oni_t0 )) -gt 30 ]; then oni_fails=0; else oni_fails=$((oni_fails + 1)); fi
    done
    clear
    cat <<'EOF'


      Oni Blue's desktop couldn't start on this computer.

      Restart, and in the menu on the USB stick choose
      "Install Oni Blue (safe graphics)".

      What went wrong is written in /run/user/1000/oni-live-session.log
      (type: less /run/user/1000/oni-live-session.log)

EOF
fi
