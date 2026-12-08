#!/bin/bash
# Test VM only (account oni/oni). Work apps: the VPN editor and its plugins, Kerberos
# sign-in, and Bazaar's Curated tab (/etc/bazaar/config.yaml): Bazaar reads it through
# host-etc, shows the tab, and every app on it is one Bazaar can find on Flathub.
# Run by scripts/vm-checks/run.sh workapps. Writes /mnt/oniout/check-workapps.txt and
# workapps-*.png.
O=/mnt/oniout
exec > $O/check-workapps.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? 2>/dev/null | head -1)")
H=/var/home/oni
SIG=$(ls $R/hypr 2>/dev/null | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H PATH=/usr/local/bin:/usr/bin:/bin "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
note() { echo "      $*"; }
shot() { as timeout 30 grim "$O/workapps-$1.png" && note "screenshot workapps-$1.png"; }
BZ=io.github.kolunmi.Bazaar

echo "== 1. Work VPNs and sign-in"
ok "the VPN editor is here (Advanced Network Configuration)" "command -v nm-connection-editor"
for v in openvpn openconnect libreswan sstp; do
    ok "NetworkManager has the $v plugin" "test -f /usr/lib/NetworkManager/VPN/nm-$v-service.name"
done
ok "kinit and klist (Kerberos sign-in)" "command -v kinit && command -v klist"
as setsid nm-connection-editor >/dev/null 2>&1 &
sleep 4
ok "the VPN editor opens" "as hyprctl clients -j | jq -e 'any(.[]; .class == \"nm-connection-editor\")'"
shot 1-vpn-editor
pkill -u oni -f nm-connection-editor

echo; echo "== 2. Bazaar's Curated tab"
ok "Bazaar may read the host's /etc (override)" "flatpak override --show $BZ | grep -qx 'filesystems=host-etc:ro;'"
ok "... and reads the page through it" "as flatpak run --command=cat $BZ /run/host/etc/bazaar/config.yaml | grep -q '^rows:'"
ok "the page parses, and Bazaar hides none of its apps" "python3 -c \"
import yaml
ids=[a for r in yaml.safe_load(open('/etc/bazaar/config.yaml'))['rows'] for a in r['section']['appids']['list']]
hidden={l.strip() for l in open('/etc/bazaar/blocklist.txt') if l.strip() and not l.startswith('#')}
assert ids and not hidden & set(ids)\""
pkill -u oni -f bazaar; sleep 1
as setsid flatpak run $BZ >/dev/null 2>&1 &
for i in $(seq 1 60); do as hyprctl clients -j | jq -e 'any(.[]; .class == "io.github.kolunmi.Bazaar")' >/dev/null 2>&1 && break; sleep 1; done
ok "Bazaar opens" "as hyprctl clients -j | jq -e 'any(.[]; .class == \"io.github.kolunmi.Bazaar\")'"
sleep 20   # Flathub's catalog loads
shot 2-bazaar
# The Curated tab, left of Explore in the header (VM_RES=2560x1600, Bazaar fills the screen)
read -r SW SH < <(as hyprctl monitors -j | jq -r '.[0] | "\(.width) \(.height)"')
note "screen ${SW}x${SH}"
python3 $O/click.py $((SW * 1097 / 2560)) $((SH * 67 / 1600)) "$SW" "$SH"
sleep 6
shot 3-curated
# Its search (the desktop search provider, the same catalog as the window) leaves out what
# blocklist.txt hides, and still finds the rest
srch() { as gdbus call --session --dest io.github.kolunmi.Bazaar.SearchProvider --object-path /io/github/kolunmi/Bazaar/SearchProvider --method org.gnome.Shell.SearchProvider2.GetInitialResultSet "$1" 2>&1; }
note "search zoom: $(srch "['zoom']" | cut -c1-200)"
note "search 1password: $(srch "['1password']" | cut -c1-200)"
note "search proton pass: $(srch "['proton', 'pass']" | cut -c1-200)"
ok "Bazaar's search finds Zoom" "srch \"['zoom']\" | grep -q us.zoom.Zoom"
ok "... but not Flathub's 1Password (blocklist.txt)" "! srch \"['1password']\" | grep -q com.onepassword.OnePassword"
ok "... nor Flathub's Proton Pass" "! srch \"['proton', 'pass']\" | grep -q me.proton.Pass"
python3 $O/click.py $((SW / 2)) $((SH / 2)) "$SW" "$SH" >/dev/null 2>&1
for i in 1 2 3 4 5 6; do python3 $O/press.py pagedown >/dev/null 2>&1; done
sleep 2
shot 4-curated-end
pkill -u oni -f bazaar
as journalctl --user -b --no-pager -o cat 2>/dev/null | grep -i -E 'bazaar.*(curated|yaml|config)|curated' | tail -5 | sed 's/^/      log: /'
echo "passed $P, failed $F"
