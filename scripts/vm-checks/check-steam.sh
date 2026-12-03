#!/bin/bash
# Test VM only (account oni/oni). The real Steam from Flathub (as Bazaar installs it):
# controller rules in place, Steam starts and shows a window, Big Picture's real class and
# title (what rules.lua matches) and that it opens full screen. Not in the default set: the
# first run downloads over 1 GB (Steam, its runtimes, then Steam's own update). No Steam
# account is used. Run by scripts/vm-checks/run.sh steam. Writes check-steam.txt, steam-*.png.
O=/mnt/oniout
exec > $O/check-steam.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
# An X11 app (through XWayland) needs DISPLAY, as the session has it
X=":$(ls /tmp/.X11-unix | sed -n 's/^X//p' | head -1)"
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DISPLAY=$X DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
shot() { sleep "${2:-1}"; as timeout 30 grim $O/steam-$1.png; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
steamwins() { as hyprctl clients -j | jq -c '[.[] | select(.class | test("^steam"; "i")) | {class, title, fullscreen, xwayland}]'; }
wait_for() { local end=$((SECONDS + $2)); until eval "$1" >/dev/null 2>&1; do [ $SECONDS -ge $end ] && return 1; sleep 5; done; }

ok "controller rules are in the image (steam-devices)" "test -f /usr/lib/udev/rules.d/60-steam-input.rules"
ok "the person at the computer may use /dev/uinput (Steam Input)" "getfacl -p /dev/uinput | grep -q '^user:oni:rw'"
ok "power profiles service runs (DMS's power menu)" "busctl --system status org.freedesktop.UPower.PowerProfiles"

if ! flatpak info com.valvesoftware.Steam >/dev/null 2>&1; then
    echo "installing Steam from Flathub..."
    timeout 480 flatpak install -y --noninteractive --system flathub com.valvesoftware.Steam 2>&1 | tail -3
fi
ok "Steam installs from Flathub" "flatpak info com.valvesoftware.Steam"
flatpak info com.valvesoftware.Steam >/dev/null 2>&1 || { echo "passed $P, failed $F"; exit 0; }

# First start: Steam updates itself (a small window), then its login window
as sh -c 'flatpak run com.valvesoftware.Steam >/tmp/steam.log 2>&1 &'
wait_for '[ "$(steamwins)" != "[]" ]' 300
ok "a Steam window shows (first start)" "[ \"\$(steamwins)\" != \"[]\" ]"
echo "windows: $(steamwins)"
shot 1-first 2
wait_for 'steamwins | grep -q -i "sign in\|steam\""' 240
sleep 20; echo "windows after update: $(steamwins)"; shot 2-login

# Big Picture: the real window's class and title, and full screen. Steam opens it only after
# a sign-in, and the check uses no account: then it stops here (the stand-ins in
# check-bigpicture.sh cover our rule; the owner checked the real title on hardware).
if steamwins | grep -q '"title":"Sign in to Steam"'; then
    echo "SKIP  Big Picture: Steam waits for a sign-in (no account in the test VM)"
    as flatpak run com.valvesoftware.Steam -shutdown >/dev/null 2>&1; sleep 10
    echo "passed $P, failed $F"; exit 0
fi
as flatpak run com.valvesoftware.Steam steam://open/bigpicture >/dev/null 2>&1 &
wait_for 'steamwins | grep -q "Big Picture"' 90
echo "windows in Big Picture: $(steamwins)"
ok "Big Picture's window is class steam, title Steam Big Picture Mode" "steamwins | grep -q '\"class\":\"steam\",\"title\":\"Steam Big Picture Mode\"'"
ok "Big Picture opens full screen" "steamwins | jq -e '.[] | select(.title == \"Steam Big Picture Mode\") | .fullscreen == 2'"
shot 3-bigpicture 2
tail -5 /tmp/steam.log 2>/dev/null
as flatpak run com.valvesoftware.Steam -shutdown >/dev/null 2>&1; sleep 10
echo "passed $P, failed $F"
