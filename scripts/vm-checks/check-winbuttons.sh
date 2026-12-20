#!/bin/bash
# Test VM only (account oni/oni). The window buttons our Quickshell apps draw themselves
# (qml/OniWindowButtons.qml): maximize, restore, close, drag the top strip, double-click it.
# Clicks go through a real pointer (click.py). Run by scripts/vm-checks/run.sh winbuttons.
# Writes /mnt/oniout/check-winbuttons.txt and wb-*.png.
O=/mnt/oniout
exec > $O/check-winbuttons.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
shot() { sleep "${2:-1.5}"; as timeout 30 grim $O/wb-$1.png; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
read -r SW SH < <(as hyprctl monitors -j | jq -r '.[0] | "\((.width / .scale) | floor) \((.height / .scale) | floor)"')
click() { python3 $O/click.py "$1" "$2" "$SW" "$SH" "${@:3}"; sleep 1.2; }
win() { as hyprctl clients -j | jq -c --arg t "$1" '[.[] | select(.title == $t and (.class | startswith("com.onitsoga.OniBlue.")))][0] // empty'; }
geo() { G=$(win "$1"); X=$(jq '.at[0]' <<<"$G"); Y=$(jq '.at[1]' <<<"$G"); WW=$(jq '.size[0]' <<<"$G"); WH=$(jq '.size[1]' <<<"$G"); }

for app in Wallpapers Security; do
    k=$(tr A-Z a-z <<<"$app")
    case $app in Wallpapers) cmd=/usr/libexec/oni-blue/wallpapers ;; Security) cmd=/usr/libexec/oni-blue/security-app ;; esac
    as systemd-run --user --collect --quiet "$cmd"
    for _ in $(seq 30); do [ -n "$(win $app)" ] && break; sleep 0.5; done
    ok "$app: window opens" "[ -n \"\$(win $app)\" ]"
    sleep 2; geo $app; X0=$X; Y0=$Y; W0=$WW; H0=$WH
    echo "      $app at $X,$Y size ${WW}x$WH on ${SW}x$SH"
    shot "$k-1-open" 0.5
    # The buttons: 32 px, 8 apart, 12 from the right and 10 from the top (OniWindowButtons)
    MX=$((X + WW - 68)); CX=$((X + WW - 28)); BY=$((Y + 26))
    click $MX $BY; geo $app
    ok "$app: maximize makes it bigger" "[ $WW -gt $W0 ] && [ $WH -ge $H0 ]"
    shot "$k-2-max" 0.3
    click $((X + WW - 68)) $((Y + 26)); geo $app
    ok "$app: restore puts the size back" "[ $WW -eq $W0 ] && [ $WH -eq $H0 ]"
    # Tiled (the default since 2026-12-14), a drag drops it back into its own place, so float
    # it first; the double-click checks then compare with the floating size
    as hyprctl eval "hl.dispatch(hl.dsp.window.float({ action = \"enable\", window = \"address:$(win $app | jq -r .address)\" }))" >/dev/null 2>&1
    sleep 1; geo $app; X0=$X; Y0=$Y; W0=$WW
    ok "$app: floats" "[ \"\$(win $app | jq .floating)\" = true ]"
    # Drag the top strip (the free space left of the buttons)
    click $((X + WW - 160)) $((Y + 22)) drag 120 80; geo $app
    ok "$app: dragging the top strip moves it" "[ $X -ne $X0 ] || [ $Y -ne $Y0 ]"
    echo "      moved to $X,$Y"
    click $((X + WW - 160)) $((Y + 22)) double; geo $app
    ok "$app: double-click on the strip maximizes" "[ $WW -gt $W0 ]"
    click $((X + WW - 160)) $((Y + 22)) double; geo $app
    ok "$app: double-click again restores" "[ $WW -eq $W0 ]"
    shot "$k-3-back" 0.3
    click $((X + WW - 28)) $((Y + 26))
    sleep 1
    ok "$app: close button closes it" "[ -z \"\$(win $app)\" ]"
done

echo "passed $P, failed $F"
