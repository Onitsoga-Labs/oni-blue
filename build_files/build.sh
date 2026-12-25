#!/usr/bin/env bash
set -euo pipefail
# A failed check names its line, so a silent `test`/`grep -q` failure is findable in the log
trap 'echo "FAIL: build.sh line $LINENO: $BASH_COMMAND" >&2' ERR

# Ours: config.toml (system_files) names the greeter, so dux-greeter's install script left
# it alone; greetd's own copy lands as .rpmnew. Enabled by hand, never `dms-greeter enable`
# (it asks questions and edits more than this).
rm -f /etc/greetd/config.toml.rpmnew /etc/greetd/config.toml.backup-*
systemctl enable greetd.service oni-greeter-keyboard.service
chmod 0755 /usr/libexec/oni-blue/greeter-keyboard /usr/libexec/oni-blue/safe-mode /usr/libexec/oni-blue/safe-mode-note
# PIN login (ONI-192): a socket, no daemon; the start-up step only runs once an account
# has a PIN. oni-passwd: the password, disk and chip (ujust password), also a socket.
systemctl enable oni-pin.socket oni-pin-boot.service oni-passwd.socket
chmod 0755 /usr/libexec/oni-blue/oni-pin
# DMS's own files, to read: since 2.2 its shell lives inside /usr/bin/dms, and DMS unpacks
# it at start. Unpacked here the same way, by DMS (any command that looks for its shell;
# DMS refuses root), into /tmp, which the image doesn't keep. Nothing runs from this copy:
# the checks below read it and the greeter colors use its templates.
mkdir -p /tmp/dms/rt /tmp/dms/cfg
chmod 700 /tmp/dms/rt
chown -R nobody /tmp/dms
as_nobody() { setpriv --reuid=nobody --regid=nobody --clear-groups env HOME=/tmp/dms XDG_RUNTIME_DIR=/tmp/dms/rt "$@"; }
as_nobody timeout 300 dms doctor >/dev/null 2>&1 || true   # unpacks first, then checks the session (none here)
shells=(/tmp/dms/rt/dms-shell/*/shell.qml)
[ "${#shells[@]}" = 1 ]
test -f "${shells[0]}"
DMS_QML=${shells[0]%/shell.qml}
[ "$(sed 's/^v//' "$DMS_QML/VERSION")" = "$(rpm -q --qf '%{VERSION}' dms-cli)" ]
# DMS's runtime (dux-qt-runtime) and qs use Qt's private API, so each must be built against
# the image's Qt; upstream asks for a rebuild at every Qt update. This fails when Fedora moved
# Qt and a COPR hasn't rebuilt yet, rather than ship a desktop that may not start
# (docs/MAINTAINING.md -> DMS)
for qv in "$(as_nobody dms qs --version --verbose 2>&1)" "$(quickshell --version --verbose 2>&1)"; do
  grep -qx 'Qt: \([0-9.]*\) (built against \1)' <<<"$qv"
done
# Window animations: DMS's own "DMS" style (owner, 2026-12-20), so DMS Settings -> Animations
# shows what runs, and a change there edits it. DMS writes ~/.config/hypr/dms/animations.lua
# only once that page changes; until then general.lua loads this, made here by DMS's own
# generator (Common/CompositorAnimations.js, unchanged, run by node) with DMS's defaults.
# A new DMS brings its new style with it (docs/MAINTAINING.md -> DMS settings).
grep -q '^    compositorAnimationPreset: {$' "$DMS_QML"/Common/settings/SettingsSpec.js
grep -A1 '^    compositorAnimationPreset: {$' "$DMS_QML"/Common/settings/SettingsSpec.js | grep 'def: "dms",' >/dev/null
{ sed '1{/^\.pragma/d}' "$DMS_QML"/Common/CompositorAnimations.js
  echo 'process.stdout.write(generate("hyprland", {}));'; } > /tmp/dms/anim.js
{ printf '%s\n' "-- DMS's \"DMS\" animation style with DMS's defaults, as DMS $(rpm -q --qf '%{VERSION}' dms) writes it" \
    "-- for Settings -> Animations. Made by Oni Blue's build from DMS's own generator; loaded" \
    "-- by general.lua. Once you change that page, DMS's ~/.config/hypr/dms/animations.lua wins." ""
  node /tmp/dms/anim.js; } > /usr/share/oni-blue/hypr/animations-dms.lua
grep -q '^hl.animation({ leaf = "windowsIn", enabled = true, .*bezier = "dms_open"' /usr/share/oni-blue/hypr/animations-dms.lua
grep -q '^hl.curve("dms_movement"' /usr/share/oni-blue/hypr/animations-dms.lua
[ "$(grep -c '^hl.animation' /usr/share/oni-blue/hypr/animations-dms.lua)" -ge 30 ]
grep -q 'pcall(dofile, "/usr/share/oni-blue/hypr/animations-dms.lua")' /usr/share/oni-blue/hypr/general.lua
( ! grep -q 'slideSmooth' /usr/share/oni-blue/hypr/general.lua )
# The greeter's Oni Blue look until someone syncs their own (tmpfiles oni-blue-greeter.conf):
# the colors DMS makes from a new account's wallpaper, made here the same way, as nobody
mkdir -p /usr/share/oni-blue/greeter
as_nobody dms matugen generate --state-dir /tmp/dms --config-dir /tmp/dms/cfg \
  --shell-dir "$DMS_QML" --kind image --mode dark --run-user-templates=false \
  --value "$(jq -r .wallpaperPathDark /etc/skel/.local/state/dms/session.json)" >/dev/null
install -m 0644 /tmp/dms/dms-colors.json /usr/share/oni-blue/greeter/colors.json
# Our own windows draw their icons with DMS's icon font (Material Symbols, Apache-2.0,
# license beside it), at our own path: DMS's copy is only in memory while it runs
install -Dm0644 "$DMS_QML/DCommon/assets/fonts/material-design-icons/variablefont/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf" \
  /usr/share/oni-blue/fonts/MaterialSymbolsRounded.ttf
install -m 0644 "$DMS_QML/DCommon/assets/fonts/material-design-icons/LICENSE" /usr/share/oni-blue/fonts/LICENSE.material-symbols
# The login screen lists Oni Blue and its safe mode only: plain Hyprland (no uwsm) is
# hidden, and the uwsm session is called Oni Blue
f=/usr/share/wayland-sessions/hyprland.desktop
grep -q '^NoDisplay=true' "$f" || sed -i '/^\[Desktop Entry\]$/a NoDisplay=true' "$f"
sed -i -e 's/^Name=.*/Name=ONI BLUE/' -e '/^Name\[/d' /usr/share/wayland-sessions/hyprland-uwsm.desktop

# Ghostty cursor trail shader: vendored in system_files/usr/share/oni-blue/ghostty/shaders
# (sahaj-b/ghostty-cursor-shaders, MIT, pinned commit). No download at build time.

# Brand fonts (Outfit, Plus Jakarta Sans; OFL), vendored in system_files: the wordmark's
# faces, for any app that wants them by name.
fc-cache -f /usr/share/fonts/oni-blue-brand
test -f /usr/share/fonts/oni-blue-brand/OutfitName.ttf   # the name's font (installer, website)

# --- Updates only from us: once our signing key ships (scripts/setup-signing.sh puts it
# in system_files/etc/pki/containers/oni-blue.pub), updates from ghcr.io/onitsoga-labs
# must carry our signature: every edition (DX, base, Asahi), one key. Everything else
# is accepted as before, but per transport ("" scope), not through the top-level default:
# rpm-ostree and bootc refuse signed updates ("refusing usage") while that default is
# insecureAcceptAnything, so it becomes reject.
if [ -s /etc/pki/containers/oni-blue.pub ]; then
    jq '.default = [{"type": "reject"}]
        | reduce ("docker", "docker-daemon", "docker-archive", "oci", "oci-archive", "dir",
                  "containers-storage", "sif", "tarball") as $t
            (.; .transports[$t][""] //= [{"type": "insecureAcceptAnything"}])
        | .transports.docker["ghcr.io/onitsoga-labs"] = [{"type": "sigstoreSigned",
          "keyPath": "/etc/pki/containers/oni-blue.pub", "signedIdentity": {"type": "matchRepository"}}]' \
        /usr/share/containers/policy.json > /etc/containers/policy.json
    printf 'docker:\n  ghcr.io/onitsoga-labs:\n    use-sigstore-attachments: true\n' > /etc/containers/registries.d/oni-blue.yaml
    jq -e '.default == [{"type": "reject"}] and .transports.docker[""][0].type == "insecureAcceptAnything"
           and .transports.docker["ghcr.io/onitsoga-labs"][0].type == "sigstoreSigned"' /etc/containers/policy.json >/dev/null
fi

# --- Identity: the system says it is Oni Blue, built on Fedora --------------
# ID=oni-blue with ID_LIKE=fedora, as Bluefin does (ID=bluefin). Anything that
# asks "which OS is this?" (DMS, fastfetch, About pages) now gets Oni Blue and our
# LOGO icon, with nothing patched. Tools that need the family read ID_LIKE
# (bootc-image-builder, install scripts). The few that read ID alone are fixed
# below: toolbox (would fall back to an old Fedora) and grub2-switch-to-blscfg.
OSR=/usr/lib/os-release
FEDORA_VER="$(. $OSR && echo "$VERSION_ID")"
sed -i -e '/^VERSION=/d;/^OSTREE_VERSION=/d;/^ID=/d;/^ID_LIKE=/d;/^NAME=/d;/^PRETTY_NAME=/d;/^LOGO=/d;/^VARIANT=/d;/^VARIANT_ID=/d;/^DEFAULT_HOSTNAME=/d;/^HOME_URL=/d;/^BUG_REPORT_URL=/d;/^SUPPORT_URL=/d;/^DOCUMENTATION_URL=/d' $OSR
cat >>$OSR <<EOF
VERSION="${FEDORA_VER}"
ID=oni-blue
ID_LIKE="fedora"
NAME="ONI BLUE DX"
PRETTY_NAME="ONI BLUE DX (Fedora ${FEDORA_VER})"
VARIANT="DX"
VARIANT_ID=oni-blue-dx
LOGO=oni-blue-logo
DEFAULT_HOSTNAME="oni-blue"
HOME_URL="https://github.com/Onitsoga-Labs/oni-blue"
DOCUMENTATION_URL="https://github.com/Onitsoga-Labs/oni-blue#readme"
SUPPORT_URL="https://github.com/Onitsoga-Labs/oni-blue/issues"
BUG_REPORT_URL="https://github.com/Onitsoga-Labs/oni-blue/issues"
EOF
# toolbox picks its container from ID; give it the matching Fedora release
mkdir -p /etc/containers
printf '[general]\ndistro = "fedora"\nrelease = "%s"\n' "$FEDORA_VER" > /etc/containers/toolbox.conf
# VERSION and OSTREE_VERSION were Silverblue's own build (45.20261206.0), not ours. The
# build number (45.YYYYMMDD.N) goes in last, in the Containerfile's final step.
# The EFI folder stays "fedora" (Fedora's shim and grub live there), as Bluefin does
if [ -f /usr/sbin/grub2-switch-to-blscfg ]; then
    sed -i 's|^EFIDIR=.*|EFIDIR="fedora"|' /usr/sbin/grub2-switch-to-blscfg
    grep -q '^EFIDIR="fedora"$' /usr/sbin/grub2-switch-to-blscfg
fi
# ...but the PC's boot menu names it "Oni Blue". Shim's BOOT<arch>.CSV gives that name
# when the firmware's entry is (re)made from the fallback path. UTF-16LE, as shipped.
for csv in /usr/lib/efi/shim/*/EFI/fedora/BOOT*.CSV; do
    [ -f "$csv" ] || continue
    loader="$(iconv -f UTF-16 -t UTF-8 "$csv" | cut -d, -f1)"
    printf '%s,ONI BLUE,,This is the boot entry for ONI BLUE\n' "$loader" | iconv -f UTF-8 -t UTF-16 > "$csv"
    iconv -f UTF-16 -t UTF-8 "$csv" | grep ',ONI BLUE,,' >/dev/null
done

# --- Low RAM: lighter replacements and fewer always-on services -------------
# power-profiles-daemon replaced tuned + tuned-ppd in build-packages.sh
systemctl enable power-profiles-daemon.service
grep -q 'org.freedesktop.UPower.PowerProfiles' /usr/lib/systemd/user/dms.service.d/20-oni-wait-power.conf   # DMS waits for power profiles

# --- Sleep and battery (docs/MAINTAINING.md -> Sleep and battery) ------------
# What logind and systemd-sleep end up with, after every file (ours, Fedora's, /etc's)
eff() { systemd-analyze cat-config --no-pager "$1" | sed -n "s/^$2=//p" | tail -n1; }
[ "$(eff systemd/logind.conf HandlePowerKey)" = suspend ]          # the power button sleeps
[ "$(eff systemd/logind.conf HandleHibernateKey)" = suspend ]
[ "$(eff systemd/logind.conf HandleSuspendKeyLongPress)" = suspend ]
[ "$(eff systemd/logind.conf HandleLidSwitch)" = suspend ]          # lid: sleep on battery
[ "$(eff systemd/logind.conf HandleLidSwitchExternalPower)" = suspend ]   # and plugged in
[ "$(eff systemd/logind.conf HandleLidSwitchDocked)" = ignore ]     # docked keeps running
[ -z "$(eff systemd/logind.conf IdleAction)" ]                      # idle sleep is DMS's
for k in AllowHibernation AllowSuspendThenHibernate AllowHybridSleep; do
    [ "$(eff systemd/sleep.conf "$k")" = no ]
done
# A critical battery (2%) powers off cleanly. UPower 1.91's Auto means sleep (logind's
# Sleep), and a laptop asleep at 2% can die there. Our drop-in sets PowerOff; check what
# UPower ends up with: its main file, then UPower.conf.d in order, the last value wins.
upower_eff() { cat /etc/UPower/UPower.conf $(ls /etc/UPower/UPower.conf.d/[0-9][0-9]-*.conf 2>/dev/null | sort) | sed -n "s/^$1=//p" | tail -n1; }
[ "$(upower_eff CriticalPowerAction)" = PowerOff ]
[ "$(upower_eff AllowRiskyCriticalPowerAction)" = false ]
# New accounts' idle times and battery warnings (DMS keys, seeded once). Each timeout must
# be one DMS Settings offers, or Power & sleep would show "Never" for it.
PS_TAB=$DMS_QML/Modules/Settings/PowerSleepTab.qml
PS_VALUES="$(sed -n 's/.*readonly property var timeoutValues: \[\([0-9, ]*\)\].*/,\1,/p' "$PS_TAB" | tr -d ' ')"
SLEEP_KEYS="$(sed -n 's/^    keys="\(.*\)"$/\1/p' /usr/share/oni-blue/just/oni-blue.just)"   # ujust sleep-defaults
[ -n "$PS_VALUES" ]; [ -n "$SLEEP_KEYS" ]
for k in $SLEEP_KEYS; do
    grep -q "^    $k: {" "$DMS_QML"/Common/settings/SettingsSpec.js
    v="$(jq -r --arg k "$k" 'if has($k) then .[$k] else error("skel has no \($k)") end' /etc/skel/.config/dms/settings.json)"
    case "$k" in *Timeout) case "$PS_VALUES" in *",$v,"*) ;; *) echo "FAIL: $k=$v isn't a DMS timeout choice ($PS_VALUES)" >&2; exit 1 ;; esac ;; esac
done
jq -e '.lockBeforeSuspend == true and .batteryNotifyLow == true and .batteryAutoPowerSaver == true and .acProfileName == "1"' /etc/skel/.config/dms/settings.json >/dev/null
# DMS's fade to lock finishes on an animation, which stalls once the screens are off, so
# with the screens dark before the lock it would never lock until sleep. Lock without it.
jq -e '.fadeToLockEnabled == false' /etc/skel/.config/dms/settings.json >/dev/null
jq -e '.batteryMonitorTimeout < .batteryLockTimeout and .acMonitorTimeout < .acLockTimeout' /etc/skel/.config/dms/settings.json >/dev/null   # dark first, then the lock
# The docs say sleep counts from the lock: DMS restarts its idle timers when the screen locks
grep -q 'onIsShellLockedChanged: _rearmIdleMonitors()' "$DMS_QML"/Services/IdleService.qml
grep -aq 'Lock before suspend' /usr/bin/dms   # lock before sleep: DMS's sleep delay inhibitor
grep -q '^sleep-defaults ' /usr/share/oni-blue/just/oni-blue.just
# A mouse wakes desktops (not laptops) from sleep
udevadm verify --resolve-names=never /usr/lib/udev/rules.d/90-oni-blue-wake.rules >/dev/null
grep -q 'chassis_type' /usr/lib/udev/rules.d/90-oni-blue-wake.rules
# No ordering cycle at boot: systemd breaks one by dropping a job, which once stopped all logins
( ! systemd-analyze verify --man=no default.target 2>&1 | grep -i 'ordering cycle' )
grep -qx 'After=dms.service' /usr/lib/systemd/user/app-.service.d/50-oni-after-tray.conf   # login apps wait for the tray
# Password prompts come from DMS itself (its polkit agent, themed like the shell).
# No second agent: hyprpolkitagent took the session first, so DMS's prompt never
# showed, and it cost ~40 MB at every login.
# Cellular modems are rare on desktops; it starts again if enabled for a modem.
systemctl disable ModemManager.service
# systemd-homed manages portable home folders; nothing here uses it (accounts are classic
# ones and PAM doesn't ask it). Off saves a root service (~2 MB). `systemctl enable
# --now systemd-homed` turns it back on.
systemctl disable systemd-homed.service systemd-homed-activate.service
# Firewall: our own nftables table instead of firewalld (32-42 MB less), the same
# protection as the FedoraWorkstation zone, port 22 closed (docs/MAINTAINING.md → Firewall).
# firewalld is out of the image (build-packages.sh), and no other firewall DMS's Firewall page
# drives (firewalld, ufw) may come in: the page would say no rules apply while ours are on.
for p in firewalld ufw; do ( ! rpm -q $p >/dev/null ); done
for c in firewalld firewall-cmd ufw; do ( ! command -v $c >/dev/null ); done
systemctl enable oni-firewall.service
# A PC that had switched to firewalld gets ours back, once, with a notice per account
systemctl enable oni-firewalld-gone.service
systemctl --global enable oni-firewall-back.service
chmod 0755 /usr/libexec/oni-blue/firewall-back-notice
chmod 0755 /usr/libexec/oni-blue/firewall /usr/lib/NetworkManager/dispatcher.d/50-oni-blue-firewall
# Never `flush ruleset`: it would wipe libvirt's, Podman's and Tailscale's rules
( ! grep -n '^[^#]*flush ruleset' /usr/share/oni-blue/firewall/oni-blue.nft /usr/libexec/oni-blue/firewall \
    /usr/lib/systemd/system/oni-firewall.service /usr/lib/NetworkManager/dispatcher.d/50-oni-blue-firewall )
# The named rules (Security → Firewall) start with six, all off: their ports are closed
# until turned on (owner, 2026-12-07). The image never ships /etc/oni-blue/firewall-rules.json.
jq -e 'length == 6 and all(.[]; .on == false and (.id | test("^[a-z0-9-]+$")))' /usr/share/oni-blue/firewall/default-rules.json >/dev/null
test ! -e /etc/oni-blue/firewall-rules.json
# A rule starts on only where its app is found: none of the programs it looks for is in the image
jq -r '.[] | (.paths // [])[]' /usr/share/oni-blue/firewall/default-rules.json | while read -r p; do
    test ! -e "$p" || { echo "FAIL: $p is in the image, so its firewall rule would start on" >&2; exit 1; }; done
# The unit's sandbox keeps /etc read-only except /etc/oni-blue, where the first load saves them
grep -qx 'ReadWritePaths=-/etc/oni-blue' /usr/lib/systemd/system/oni-firewall.service
grep -qx 'd /etc/oni-blue 0755 root root -' /usr/lib/tmpfiles.d/oni-blue-etc.conf
# Load the rules in a throwaway network namespace (nft needs one). A broken personal
# file leaves ours in place, and the load still counts (the service stays on); an old
# `open 22` line becomes the SSH rule, on; KDE Connect closed the old way (a TCP and a UDP
# line) with its app installed stays closed; a port typo in a saved rule drops that range
# alone; an off rule above 1024 can't be deleted (its ports would open).
if unshare -rn true 2>/dev/null; then
  mkdir -p /tmp/fw/bad /tmp/fw/good /tmp/fw/typo /tmp/fw/kde/root/var/lib/flatpak/app/org.kde.kdeconnect /tmp/fw/bin
  printf '#!/bin/sh\n[ "$3" = oni-firewall.service ]\n' > /tmp/fw/bin/systemctl; chmod 0755 /tmp/fw/bin/systemctl   # "ours is on"
  echo garbage > /tmp/fw/bad/x.nft
  echo 'add element inet oni_blue open_tcp { 22 }' > /tmp/fw/good/local.nft
  printf '%s\n' 'delete element inet oni_blue open_tcp { 1714-1764 }' 'delete element inet oni_blue open_udp { 1714-1764 }' > /tmp/fw/kde/local.nft
  echo '{"version":1,"rules":[{"id":"t","name":"T","ports":"80-70000, 81","proto":"tcp","on":true},{"id":"o","name":"O","ports":"53317","proto":"both","on":false}]}' > /tmp/fw/typo.json
  unshare -rn bash -euo pipefail -c '
    nft -c -f /usr/share/oni-blue/firewall/oni-blue.nft
    ONI_FW_DIR=/tmp/fw/bad ONI_FW_SAVED=/tmp/fw/bad.json /usr/libexec/oni-blue/firewall load 2>&1 | grep "yours are not" >/dev/null
    nft get element inet oni_blue open_tcp "{ 8080 }" >/dev/null
    ( ! nft get element inet oni_blue open_tcp "{ 53317 }" >/dev/null 2>&1 )
    ONI_FW_DIR=/tmp/fw/good ONI_FW_SAVED=/tmp/fw/good.json /usr/libexec/oni-blue/firewall load
    nft get element inet oni_blue open_tcp "{ 22 }" >/dev/null
    jq -e "any(.rules[]; .id == \"ssh\" and .on)" /tmp/fw/good.json >/dev/null
    ( ! grep -q element /tmp/fw/good/local.nft )
    chmod 600 /tmp/fw/good.json; ONI_FW_DIR=/tmp/fw/good ONI_FW_SAVED=/tmp/fw/good.json /usr/libexec/oni-blue/firewall load
    test "$(stat -c %a /tmp/fw/good.json)" = 644
    cp /tmp/fw/good.json /tmp/fw/before.json   # a change even ours cannot load is undone
    ( ! PATH=/tmp/fw/bin:$PATH ONI_FW_RULES=/tmp/fw/none.nft ONI_FW_DIR=/tmp/fw/good ONI_FW_SAVED=/tmp/fw/good.json /usr/libexec/oni-blue/firewall rule-on ssh off 2>/dev/null )
    cmp /tmp/fw/good.json /tmp/fw/before.json
    PATH=/tmp/fw/bin:$PATH ONI_FW_DIR=/tmp/fw/good ONI_FW_SAVED=/tmp/fw/good.json /usr/libexec/oni-blue/firewall rule-on ssh off >/dev/null
    ( ! nft get element inet oni_blue open_tcp "{ 22 }" >/dev/null 2>&1 )
    ONI_FW_DIR=/tmp/fw/kde ONI_FW_SAVED=/tmp/fw/kde.json ONI_FW_ROOTFS=/tmp/fw/kde/root /usr/libexec/oni-blue/firewall load
    ( ! nft get element inet oni_blue open_tcp "{ 1720 }" >/dev/null 2>&1 )
    ( ! nft get element inet oni_blue open_udp "{ 1716 }" >/dev/null 2>&1 )
    jq -e "any(.rules[]; .id == \"kdeconnect\" and (.on | not)) and (.rules | length) == 6" /tmp/fw/kde.json >/dev/null
    ONI_FW_DIR=/tmp/fw/typo ONI_FW_SAVED=/tmp/fw/typo.json /usr/libexec/oni-blue/firewall load
    nft get element inet oni_blue open_tcp "{ 81 }" >/dev/null
    ( ! nft get element inet oni_blue open_tcp "{ 80 }" >/dev/null 2>&1 )
    ( ! ONI_FW_DIR=/tmp/fw/typo ONI_FW_SAVED=/tmp/fw/typo.json /usr/libexec/oni-blue/firewall rule-delete o 2>/dev/null )
    jq -e "any(.rules[]; .id == \"o\")" /tmp/fw/typo.json >/dev/null
    ( ! nft get element inet oni_blue open_tcp "{ 53317 }" >/dev/null 2>&1 )'
  rm -rf /tmp/fw
else
  # shortcut: no user namespaces in this builder, so nft can't check; local builds do
  echo "WARN: firewall rules not checked with nft (no network namespace here)" >&2
fi
# Security app (password, PIN, fingerprints, auto-login, accounts, firewall): its own
# Quickshell window (runs only while open) and launcher entry. The firewall page reads
# `firewall list`, ss and ip as you (no root); its changes run the helper through pkexec,
# so DMS's password prompt asks (MAINTAINING → Security app)
test -x /usr/libexec/oni-blue/security-app; bash -n /usr/libexec/oni-blue/security-app
test -s /usr/share/oni-blue/security-app/shell.qml
test ! -e /usr/libexec/oni-blue/firewall-app   # merged into Security (2026-12-03)
command -v ss ip qs >/dev/null
# Wallpapers and Security draw their own maximize and close (shared OniWindowButtons.qml),
# so our title bar stays off them
for a in Wallpapers Security AiTools Packages Tasks; do grep -qP "^com\\\\.onitsoga\\\\.OniBlue\\\\.$a\tnobar\$" /usr/share/oni-blue/hypr/hyprbars-defaults.txt; done
# Each app has its own app id: DMS keeps its own (dev.duxlabs.shell) opaque, so ours follow DMS's Window opacity
for a in wallpapers-app:Wallpapers security-app:Security ai-tools-app:AiTools packages-app:Packages tasks-app:Tasks; do
    head -1 "/usr/share/oni-blue/${a%%:*}/shell.qml" | grep -qx "//@ pragma AppId com.onitsoga.OniBlue.${a#*:}"
done
for a in wallpapers-app security-app ai-tools-app packages-app tasks-app; do test -f "/usr/share/oni-blue/$a/OniWindowButtons.qml"; grep -q 'OniWindowButtons {' "/usr/share/oni-blue/$a/shell.qml"; done
# They tile like any window (owner, 2026-12-14): no float rule for them
! grep -q 'OniBlue.*float = true' /usr/share/oni-blue/hypr/rules.lua || { echo "FAIL: one of our apps has a float rule; they tile" >&2; exit 1; }
# Scheduled Tasks: commands at login, at start or on a schedule (docs/MAINTAINING.md -> Scheduled Tasks)
test -x /usr/libexec/oni-blue/tasks-app; bash -n /usr/libexec/oni-blue/tasks-app
/usr/libexec/oni-blue/oni-tasks --self-test
test -s /usr/share/oni-blue/tasks-app/shell.qml
grep -qx 'Exec=/usr/libexec/oni-blue/tasks-app' /usr/share/applications/com.onitsoga.OniBlue.Tasks.desktop
desktop-file-validate /usr/share/applications/com.onitsoga.OniBlue.Tasks.desktop
grep -qx 'Exec=/usr/libexec/oni-blue/security-app' /usr/share/applications/com.onitsoga.OniBlue.Security.desktop
desktop-file-validate /usr/share/applications/com.onitsoga.OniBlue.Security.desktop
test ! -e /usr/share/applications/com.onitsoga.OniBlue.Firewall.desktop
test -u /usr/bin/pkexec
grep -q '<annotate key="org.freedesktop.policykit.exec.path">/usr/libexec/oni-blue/firewall</annotate>' \
    /usr/share/polkit-1/actions/com.onitsoga.oniblue.firewall.policy
python3 -c "import xml.dom.minidom as m; m.parse('/usr/share/polkit-1/actions/com.onitsoga.oniblue.firewall.policy')"
# Its firewall changes go through pkexec only, never a password typed into the window
grep -q '\["pkexec", helper\]' /usr/share/oni-blue/security-app/shell.qml
mkdir -p /tmp/fwl; echo 'add element inet oni_blue open_tcp { 22 }' > /tmp/fwl/local.nft
chmod 755 /tmp/fwl
ONI_FW_DIR=/tmp/fwl ONI_FW_SAVED=/tmp/fwl/none.json setpriv --reuid=65534 --regid=65534 --clear-groups /usr/libexec/oni-blue/firewall list \
    | jq -e '(.rules | length) == 6 and any(.rules[]; .id == "ssh" and .on) and .other == false' >/dev/null
test ! -e /tmp/fwl/none.json
rm -rf /tmp/fwl
# Location is the person's choice: GeoClue answers no app unless its agent runs, and the
# agent starts only for accounts that chose "Use my location" in the installer (it writes
# ~/.config/autostart/geoclue-demo-agent.desktop; `ujust location on|off` changes it later).
f=/etc/xdg/autostart/geoclue-demo-agent.desktop
grep -q '^Hidden=' "$f" || echo 'Hidden=true' >> "$f"
grep -q '^Hidden=true$' "$f"
# Nothing that sends data to a service is on by default (owner's rule); the installer's
# Privacy screen turns single things on. Fedora's countme tells Fedora's servers once a
# week that this PC exists: off (`ujust countme on`). Homebrew's analytics are switched
# off once, when Homebrew is first unpacked (brew-setup.service.d/10-oni-blue.conf).
# NetworkManager's connectivity check: off (NetworkManager/conf.d/50-oni-blue-connectivity.conf).
# `ujust privacy` shows all of them.
systemctl disable rpm-ostree-countme.timer

# --- System monitor extras (DMS system monitor, Ctrl+Shift+Esc) ----------
# 1. per-app network use: nethogs gets the rights it needs to see other apps' traffic
# Admins only (wheel): with these rights it sees every account's programs. chgrp first,
# it clears capabilities.
chgrp wheel "$(command -v nethogs)"; chmod 0750 "$(command -v nethogs)"
setcap "cap_net_admin,cap_net_raw,cap_dac_read_search,cap_sys_ptrace+pe" "$(command -v nethogs)"
# 2. CPU power draw: udev rule in /usr/lib/udev/rules.d/90-oni-blue-powercap.rules (admins only)
# 3. fans: sensors are detected on first boot (oni-sensors-detect.service)
systemctl enable oni-sensors-detect.service lm_sensors.service

# Hide rofi's own launcher entries everywhere (rofi is only for the quit dialog)
for f in /usr/share/applications/rofi.desktop /usr/share/applications/rofi-theme-selector.desktop; do
  sed -i '/^\[Desktop Entry\]$/a NoDisplay=true' "$f"
done
# Hide in Hyprland: every GNOME/KDE-only app (DMS's launcher ignores OnlyShowIn),
# plus duplicates of our own apps.
HID=/usr/share/oni-blue/hyprland/applications
mkdir -p "$HID"
hide() { [ -f "$1" ] || return 0; sed '/^\[Desktop Entry\]$/a NoDisplay=true' "$1" > "$HID/$(basename "$1")"; }
for f in /usr/share/applications/*.desktop; do
  osi="$(grep -m1 '^OnlyShowIn=' "$f" || true)"
  if [ -n "$osi" ] && [[ "$osi" != *Hyprland* ]]; then hide "$f"; fi
done
hide /usr/share/applications/org.gnome.ColorProfileViewer.desktop

# --- Services --------------------------------------------------------------
systemctl enable oni-flatpak-tray.service   # tray icons for Flatpak apps
systemctl enable oni-flatpak-install.service  # desktop apps from Flathub (first boot, then new ones)
systemctl enable oni-vendor-browsers.timer  # shortcut: kept only for installs made before 2026-12-02, delete when none are left (daily update of Chrome, Edge, Vivaldi from their makers)
systemctl --global enable oni-vendor-browsers-notice.timer  # same shortcut: a notification when one of them stops getting updates
systemctl --global enable oni-apps-status.service oni-apps-status.path  # a notice while they download
chmod 0755 /usr/libexec/oni-blue/flatpak-install /usr/libexec/oni-blue/flatpak-tidy /usr/libexec/oni-blue/apps-status /usr/libexec/oni-blue/pdf-viewer /usr/libexec/oni-blue/flatpak-unused
sh -n /usr/libexec/oni-blue/flatpak-unused; ( ! grep -rn -e '--system.*--unused' -e '--unused.*--system' /usr/share/oni-blue/just )   # flatpak-unused keeps other accounts' runtimes
bash -n /usr/libexec/oni-blue/flatpak-tidy; ( ! grep -h -e "--unused" /usr/libexec/oni-blue/flatpak-tidy /usr/libexec/oni-blue/flatpak-install | grep -v "^ *#" >/dev/null )   # root never runs --unused (other accounts' apps)
systemctl --global enable dms.service       # DMS shell for every user (Hyprland session only, see its drop-in)
systemctl --global enable oo7-daemon.service  # the password store; takes the login password from pam_oo7 (its drop-in skips the greeter)
# Saved passwords (docs/MAINTAINING.md -> Saved passwords): passwd re-keys the keyring too
# (pam_oo7 has the old password there; chpasswd has none, so oni-pin does it itself),
# a notice at login when it didn't open, and SSH_AUTH_SOCK names the agent you picked.
# Fedora's file has a tab before postlogin
grep -q pam_oo7 /etc/pam.d/passwd || sed -i 's/^\(password[[:space:]]*substack[[:space:]]*postlogin\)$/-password   optional\tpam_oo7.so\n\1/' /etc/pam.d/passwd
chmod 0755 /usr/libexec/oni-blue/passwords /usr/libexec/oni-blue/flatpak-cli /usr/libexec/oni-blue/bin/pancakeslicer-cli \
    /usr/libexec/oni-blue/electron-keyring /usr/libexec/oni-blue/autologin-keyring /usr/libexec/oni-blue/lock-1password
systemctl --global enable oni-passwords-check.service
# Auto-login opens the keyring with the password typed at start-up (pam.d/oni-keyring-open);
# 1Password locks when the screen locks (only where it's installed).
systemctl enable oni-autologin-keyring.service
systemctl --global enable oni-1password-lock.service
# Electron apps keep their own secrets in the keyring (they'd use "basic" on Hyprland):
# Signal and Slack through their Flatpak override, VS Code through argv.json, at login and
# when a Flatpak app is installed
systemctl --global enable oni-electron-keyring.service oni-electron-keyring.path
systemctl --global enable oni-ups-check.service    # offer UPS setup when one is plugged in
systemctl --global enable oni-xembed-tray.service   # old X11 apps' tray icons in DMS's tray
systemctl --global enable oni-dms-power-late.service   # power profiles after a slow first boot
systemctl --global enable oni-oom-notice.service   # says which app was closed when memory ran out
chmod 0755 /usr/libexec/oni-blue/dms-relock
systemctl --global enable oni-dms-relock.service   # lock screen back if DMS restarts while locked
chmod 0755 /usr/bin/oni-setup-ups /usr/libexec/oni-blue/ups-check
systemctl enable oni-ups-boot.service   # finishes a UPS setup made before 2026-12-15 (starts at boot)
chmod 0755 /usr/bin/oni-launcher
chmod 0755 /usr/libexec/oni-blue/wallpaper-any
systemctl --global enable oni-wallpaper-any.path  # a picture put in Wallpapers/Any shows in dark and light mode
chmod 0755 /usr/libexec/oni-blue/wallpapers
systemctl --global enable oni-wallpaper-next.path  # a wallpaper picked for the other mode (Wallpapers app) is used on the switch
test -f /usr/lib/systemd/user/oni-wallpaper-any.service
systemctl enable oni-flatpak-update.timer          # Flathub apps update daily on their own
# Privacy controls (oniPrivacy): Camera off stays off at start-up and at login
chmod 0755 /usr/libexec/oni-blue/camera /usr/libexec/oni-blue/camera-switch /usr/libexec/oni-blue/camera-black /usr/libexec/oni-blue/privacy-apps
systemctl enable oni-camera-off-boot.service       # does nothing unless the camera is off
systemctl --global enable oni-camera-off.path      # the black picture for apps while it's off

# --- Self-protection (README section 7) ----------------------------------------
systemctl enable smartd.service                    # disk health (SMART); skips itself in a VM
systemctl enable greenboot-healthcheck.service     # health checks; 3 failed boots roll back by themselves
systemctl enable btrfs-scrub.timer                 # monthly filesystem checkup
sed -i 's|^BTRFS_SCRUB_MOUNTPOINTS=.*|BTRFS_SCRUB_MOUNTPOINTS="auto"|' /etc/sysconfig/btrfsmaintenance  # / is composefs, not Btrfs
systemctl enable oni-disk-guard.timer              # emergency disk reserve
systemctl enable rpm-ostreed-automatic.timer       # stage OS updates in the background (space-checked)
systemctl --global enable oni-disk-watch.timer     # disk-full and disk-health notifications
systemctl --global enable oni-housekeeping.timer   # weekly tidy-up: old trash, unused runtimes and images
# Fedora's grub-boot-success timer writes a flag to /boot, which is read-only on an image
# system: it failed on every login and set nothing. bootc and greenboot track boot health.
systemctl --global mask grub-boot-success.timer grub-boot-success.service
# Toolbox and distrobox keep files owned by the account's subuids in its home. A tmpfiles Z
# (chown everything, at every boot) on a home gives them to the account, and toolbox stops
# starting after a restart (ONI-230: the test VM's login layer had one).
( ! grep -rqsE '^Z[-!=~^+]*[[:space:]]+(/var)?/home' /usr/lib/tmpfiles.d /etc/tmpfiles.d )
systemctl --global enable oni-browser-default.path # links always go through the browser picker (its own setting)

# --- git for everyone: large files (Hugging Face models) and HTTPS tokens kept in the keyring,
# as macOS and Windows keep them in theirs. gh's own helper still wins for github.com once
# someone runs gh auth setup-git (it writes a per-site helper in ~/.gitconfig).
git lfs install --system --skip-repo >/dev/null
git config --system credential.helper libsecret

# --- Homebrew (apps update without a restart) ------------------------------------
systemctl preset brew-setup.service brew-update.timer brew-upgrade.timer
# Homebrew belongs to the first account (brew-setup gives it uid 1000). Its shell hooks
# run brew's own files: only for that account, never for root or another account, or
# whoever owns those files could run code as them.
sed -i 's|-d /home/linuxbrew/.linuxbrew \&\&|-O /home/linuxbrew/.linuxbrew \&\& "$(id -u)" != 0 \&\&|' /etc/profile.d/brew.sh
sed -i 's|if \[ -w /home/linuxbrew/.linuxbrew \]|if [ -O /home/linuxbrew/.linuxbrew ]|; s|if test -d /home/linuxbrew/.linuxbrew/etc/bash_completion.d|if [ -O /home/linuxbrew/.linuxbrew ] \&\& [ "$(id -u)" != 0 ] \&\& test -d /home/linuxbrew/.linuxbrew/etc/bash_completion.d|' /etc/profile.d/brew-bash-completion.sh
sed -i 's|    if test -d /home/linuxbrew/.linuxbrew$|    if test -O /home/linuxbrew/.linuxbrew; and test (id -u) -ne 0|' /usr/share/fish/vendor_conf.d/ublue-brew.fish
grep -q -- '-O /home/linuxbrew/.linuxbrew && "$(id -u)" != 0' /etc/profile.d/brew.sh
[ "$(grep -c -- '-O /home/linuxbrew/.linuxbrew' /etc/profile.d/brew-bash-completion.sh)" = 2 ]
grep -q 'test -O /home/linuxbrew/.linuxbrew; and test (id -u) -ne 0' /usr/share/fish/vendor_conf.d/ublue-brew.fish
systemctl --global enable oni-browser-setup.service  # first login: links go through the browser picker, once
systemctl --global enable oni-web-settings-seed.service   # GNOME Web: suggestions off for accounts older than its Flatpak
systemctl --global enable oni-welcome-guide.service  # a new account's first login: the welcome guide opens, once
systemctl --global enable oni-gtk-first-apply.service  # a new account's first login: DMS's GTK colors on, once (GTK 3 follows light/dark)
systemctl --global enable oni-whats-new.service       # after an update: what changed, from the image's own notes
systemctl --global enable oni-update-ready.service oni-update-ready.path  # an update waits for a restart: say so, once
systemctl --global enable oni-graphics-check.service  # at login: another image fits the graphics better (NVIDIA), or Secure Boot blocks NVIDIA's driver
systemctl --global enable oni-container-apps.timer    # toolbox and distrobox apps in the launcher and dock
systemctl --global enable oni-container-apps.path     # ...and from the first container made during a session
systemctl --global enable oni-apps-rescan.path oni-apps-rescan.service  # dock pins follow app updates
systemctl --global enable oni-presets-first-apply.service  # a new account's first login: the installer's Windows/Mac/GNOME pick, once (only with its marker)
systemctl --global enable oni-thorium-update.timer   # shortcut: kept only for installs made before 2026-12-02, delete when none are left (daily Thorium update)
systemctl --global enable oni-ai-apps-update.timer         # daily update of the desktop apps added in AI Tools
systemctl --global enable oni-ollama-update.timer        # daily Ollama update, only once installed (ujust install-ollama)
systemctl --global enable oni-blender-gpu-update.timer   # daily Blender (GPU rendering) update, only once added (ujust blender-gpu)
systemctl --global enable oni-flatpak-update-user.timer    # daily update of apps installed "just for me" (--user)
# The update timers run at midnight and catch up after the PC was off or asleep (an uptime
# timer stops counting in sleep, and Persistent= needs OnCalendar=); with no network the
# run is skipped. docs/MAINTAINING.md -> Who can update
for t in system/oni-flatpak-update.timer system/oni-vendor-browsers.timer user/oni-flatpak-update-user.timer \
         user/oni-ai-apps-update.timer user/oni-ollama-update.timer user/oni-thorium-update.timer user/oni-blender-gpu-update.timer \
         system/rpm-ostreed-automatic.timer.d/10-oni-blue-nightly.conf; do
    grep -qx 'OnCalendar=daily' "/usr/lib/systemd/$t"
    grep -qx 'Persistent=true' "/usr/lib/systemd/$t"
done
for s in system/oni-flatpak-update.service system/oni-vendor-browsers.service user/oni-flatpak-update-user.service \
         user/oni-ai-apps-update.service user/oni-ollama-update.service user/oni-blender-gpu-update.service \
         system/rpm-ostreed-automatic.service.d/20-oni-blue-online.conf; do     # Thorium's waits itself
    grep -q '^ExecCondition=.*nm-online' "/usr/lib/systemd/$s"
done
# As root, flatpak counts only root's own apps: --unused removed the runtimes of people's own
( ! grep -q '^Exec.*--unused' /usr/lib/systemd/system/oni-flatpak-update.service )

# --- First boot and login: the screen always shows something ---------------------
# uwsm waits up to 65 s for the whole boot (graphical.target) before it starts
# Hyprland. On a first boot, Homebrew's unpacking, the man page index and the
# Flathub apps' wait for the network all hold the boot open, so the login sat on a
# frozen screen for a minute. -g -1: start the desktop as soon as you log in.
# systemd-cat: uwsm's text ("Selected compositor ID", "Created unit…") goes to the
# journal, not the login screen's console, which shows for a moment at shutdown when
# the desktop closes before the shutdown animation (owner, 2026-12-03).
f=/usr/share/wayland-sessions/hyprland-uwsm.desktop
sed -i 's|^Exec=uwsm start -e |Exec=systemd-cat -t uwsm uwsm start -g -1 -e |' "$f"
grep -q '^Exec=systemd-cat -t uwsm uwsm start -g -1 -e ' "$f"
systemctl --global enable oni-startup-screen.service  # the moving mark until DMS is up
systemctl enable oni-boot-backdrop.service   # the splash's last frame behind the desktop
systemctl enable oni-splash-finish.service   # the shutdown motion finishes on screen
systemctl enable oni-preload.service         # the desktop read into memory during the login screen
chmod 0755 /usr/libexec/oni-blue/boot-backdrop /usr/libexec/oni-blue/splash-finish
# What the desktop opens first: programs, their libraries, Qt's QML and plugins, DMS,
# fonts and our own screens. installer/build.sh adds the installer.
{
  # DMS's shell runs on dux-qt-runtime, a library dms loads itself (dlopen)
  for b in /usr/bin/Hyprland /usr/bin/quickshell /usr/bin/dms /usr/lib64/libdux-qt-runtime.so.0 /usr/bin/uwsm /usr/bin/python3; do
    # dms is a static Go program and uwsm a script: ldd fails on them (no libraries to add)
    readlink -f "$b"; { ldd "$b" 2>/dev/null || true; } | awk '$3 ~ /^\// {print $3}' | xargs -r readlink -f
  done
  find /usr/lib64/qt6/qml /usr/lib64/qt6/plugins /usr/share/dux-qt-runtime /usr/share/uwsm \
       /usr/share/oni-blue/mark /usr/share/oni-blue/startup /usr/share/oni-blue/hypr \
       /usr/share/fonts/rsms-inter-fonts /usr/share/plymouth/themes/oni-blue -type f
} | sort -u > /usr/share/oni-blue/preload.list

# uwsm sets XDG_MENU_PREFIX=hyprland-; give it the standard Fedora app menu
ln -sf applications.menu /etc/xdg/menus/hyprland-applications.menu

# dconf's system database (GTK and other GSettings defaults from /etc/dconf/db)
dconf update

# --- Wallpapers: images in all/ suit both modes. DMS rotates within the current
# mode's folder, so copy them into dark/ and light/ (ostree de-duplicates them).
WP=/usr/share/backgrounds/oni-blue
find "$WP/all" -maxdepth 1 -type f ! -name README.md -exec cp -t "$WP/dark" {} + -exec cp -t "$WP/light" {} +
# The set in the image is frozen: new wallpapers would download on every PC at the next
# update. New ones go on the installer only (docs/MAINTAINING.md -> Wallpapers).
[ "$(find "$WP/dark" -type f | wc -l)" -eq 7 ]; [ "$(find "$WP/light" -type f | wc -l)" -eq 7 ]

# --- A new account starts on Oni Blue's welcome, not DMS's "What's New" for the
# release we ship. DMS skips it when its own marker (~/.config/dms/.changelog-X.Y)
# exists. Only the new-user template gets it; later DMS releases still show theirs.
DMS_LINE="$(rpm -q --qf '%{VERSION}' dms | grep -oE '^[0-9]+\.[0-9]+')"
# (Not empty: no two files in /etc/skel may be the same, see the check further down)
echo "ONI BLUE: new accounts skip DMS $DMS_LINE's What's New" > "/etc/skel/.config/dms/.changelog-$DMS_LINE"

# --- Oni Blue logo instead of Fedora's (files from the icons stage) ----------
gtk-update-icon-cache -f -t /usr/share/icons/hicolor
# Boot splash: the Oni Blue theme (system_files + pieces from the icons stage).
# It lives in the initramfs, so set it as default and rebuild that.
plymouth-set-default-theme oni-blue
KVER="$(ls /usr/lib/modules | head -1)"
dracut --no-hostonly --kver "$KVER" --reproducible --zstd --add ostree -f "/usr/lib/modules/$KVER/initramfs.img"
chmod 0600 "/usr/lib/modules/$KVER/initramfs.img"

# --- Smoke checks: fail the build if a key piece is missing -------------
for p in hyprland hyprland-guiutils dms quickshell ghostty fish uwsm rofi jq \
         dux-files lm_sensors nethogs 7zip unar qdirstat gnome-disk-utility nut-client nut \
         hyprpicker zenity fuse-libs adw-gtk3-theme fira-code-fonts; do rpm -q "$p"; done
# One terminal: Ghostty. kitty was dropped (2026-11-29); nothing needs it.
( ! rpm -q kitty >/dev/null 2>&1 ) || { echo "FAIL: kitty is installed again" >&2; exit 1; }
test ! -e /etc/skel/.config/kitty
# By family name: a pattern like "Phosphor-Bold" would read "-Bold" as a size, and
# fc-list prints the name escaped (Phosphor\-Bold), so the backslashes go first
for f in 'Google Sans Flex' 'DM Serif Display' 'Fira Code' 'Phosphor-Bold' 'Phosphor-Thin' 'Phosphor-Duotone'; do
  fc-list : family | tr ',' '\n' | tr -d '\\' | grep -xF "$f" >/dev/null || { echo "FAIL: font $f missing" >&2; exit 1; }
done
# Every font our windows load by path (DMS's icon font, copied at the top: Security, AI
# Tools, Wallpapers, browser picker...). Without it their icons turn into empty boxes.
grep -rhoE 'file:///usr/share/[^"]+\.(ttf|otf)' /usr/share/oni-blue /etc/xdg/quickshell | sort -u | sed 's#^file://##' \
  | while read -r f; do test -f "$f" || { echo "FAIL: $f is gone (a window loads that font)" >&2; exit 1; }; done
command -v nut-scanner upsc starship micro
test -f /usr/lib64/qt6/plugins/imageformats/libqwebp.so   # .webp wallpapers (qt6-qtimageformats)
# Off by default: Fedora's countme ping, systemd-homed. Homebrew's analytics switch
# goes into this file inside Homebrew's tarball (brew-setup.service.d/10-oni-blue.conf).
( ! systemctl -q is-enabled rpm-ostree-countme.timer )
( ! systemctl -q is-enabled systemd-homed.service )
tar --zstd -tf /usr/share/homebrew.tar.zst home/linuxbrew/.linuxbrew/Homebrew/.git/config >/dev/null
grep -q 'homebrew.analyticsdisabled true' /usr/lib/systemd/system/brew-setup.service.d/10-oni-blue.conf
# NetworkManager's connectivity check is off (50-oni-blue-connectivity.conf wins over
# Fedora's 20-connectivity-fedora.conf)
NetworkManager --print-config > /tmp/nm.conf 2>/dev/null
sed -n '/^\[connectivity\]/,/^\[/p' /tmp/nm.conf > /tmp/nm-connectivity.conf
grep -qx 'enabled=false' /tmp/nm-connectivity.conf
test -f /usr/share/fish/vendor_conf.d/oni-blue.fish
# A bare --icons makes eza read the next word as its value, so `ls folder` fails
( ! grep -nE -- "--icons( |')" /usr/share/fish/vendor_conf.d/oni-blue.fish )
# cd goes through zoxide; it broke once (fish 4 has no cd.fish file). It must still move.
mkdir -p /tmp/fishcheck
fish_cd=$(HOME=/tmp/fishcheck fish -i -c 'cd /usr; pwd' 2>&1 | tail -1)
[ "$fish_cd" = /usr ] || { echo "FAIL: cd in fish ended in '$fish_cd'" >&2; exit 1; }
rm -rf /tmp/fishcheck
# Boot menu: theme (rendered in the icons stage), installed systems' menu rules
test -f /usr/share/oni-blue/grub/theme.txt -a -f /usr/share/oni-blue/grub/theme.cfg -a -f /usr/share/oni-blue/grub/menu.cfg
test -f /usr/lib/bootupd/grub2-static/configs.d/05_oni-blue.cfg
[[ "$(getcap "$(command -v nethogs)")" == *cap_net_raw* ]]
# DX can build and test Oni Blue itself (scripts/run-vm.sh finds this firmware)
command -v qemu-img socat podman bcvk
# AI tools and what they build (docs/MAINTAINING.md -> AI tools): C and C++ compile and link
command -v make cmake node npm npx uv uvx pip3 >/dev/null
printf 'int main(void){return 0;}\n' | gcc -x c - -o /tmp/oni-cc-check
printf '#include <string>\nint main(){std::string s="ok";return s.size()==2?0:1;}\n' | g++ -x c++ - -o /tmp/oni-cc-check
/tmp/oni-cc-check; rm -f /tmp/oni-cc-check
python3 -c 'import os, sysconfig; assert os.path.isfile(sysconfig.get_paths()["include"] + "/Python.h")'
# Node 24.16 or newer (OpenClaw, the MCP filesystem server); global npm installs go home
node -e 'const [a,b]=process.versions.node.split(".").map(Number); process.exit(a>24||(a===24&&b>=16)?0:1)'
h=$(mktemp -d); [ "$(HOME=$h npm config get prefix)" = "$h/.local" ]; rm -rf "$h"
grep -qx 'python-downloads = "automatic"' /etc/uv/uv.toml
( ! rpm -q nodejs26-docs >/dev/null )
# The rest of the common dev and AI pieces (packages.txt), and git set up for them
command -v gh tmux git-lfs podman-compose sqlite3 patch ninja strace tesseract sox vulkaninfo >/dev/null
test -x /usr/libexec/git-core/git-credential-libsecret
git config --system --get filter.lfs.process | grep 'git-lfs filter-process' >/dev/null
test "$(git config --system --get credential.helper)" = libsecret
# Password managers' command lines for apps and AI agents; bw and keepassxc-cli come from
# the apps' Flatpaks through flatpak-cli at the end of PATH (a real install comes first)
command -v rbw rbw-agent pass gopass lpass secret-tool >/dev/null
grep -q '/usr/libexec/oni-blue/bin' /etc/profile.d/oni-blue-bin.sh
grep -qx 'PATH=${PATH:-/usr/local/bin:/usr/bin}:/usr/libexec/oni-blue/bin' /usr/lib/environment.d/60-oni-blue-bin.conf
( PATH=/usr/bin:/bin; . /etc/profile.d/oni-blue-bin.sh; . /etc/profile.d/oni-blue-bin.sh; [ "$PATH" = /usr/bin:/bin:/usr/libexec/oni-blue/bin ] )
# The 3D printing apps' and password managers' command lines for AI agents and MCP servers:
# each name links to flatpak-cli, which runs the app's Flatpak (docs/MAINTAINING.md -> 3D
# printing). With the app missing (as here) it says where to get it and exits 127, like a
# missing command.
test -x /usr/libexec/oni-blue/flatpak-cli; bash -n /usr/libexec/oni-blue/flatpak-cli
for w in prusa-slicer orca-slicer bambu-studio CuraEngine openscad bw keepassxc-cli; do
    test "$(readlink -f "/usr/libexec/oni-blue/bin/$w")" = /usr/libexec/oni-blue/flatpak-cli
    grep -q "^    $w)" /usr/libexec/oni-blue/flatpak-cli
done
( set +e; out=$(/usr/libexec/oni-blue/bin/prusa-slicer --help 2>&1); [ $? = 127 ] && echo "$out" | grep 'Bazaar' >/dev/null )
( set +e; out=$(/usr/libexec/oni-blue/bin/bw list items 2>&1); [ $? = 127 ] && echo "$out" | grep 'rbw is here' >/dev/null )
# PancakeSlicer's CLI and MCP server, from its AppImage (mounted per run: setpriv's pdeathsig unmounts)
test -x /usr/libexec/oni-blue/bin/pancakeslicer-cli; bash -n /usr/libexec/oni-blue/bin/pancakeslicer-cli; command -v setpriv >/dev/null
( set +e; out=$(HOME=/nonexistent /usr/libexec/oni-blue/bin/pancakeslicer-cli mcp 2>&1); [ $? = 127 ] && echo "$out" | grep 'Gear Lever' >/dev/null )
# VM apps: virt-viewer's window (run-vm.sh), virt-manager, libvirt by socket activation
command -v remote-viewer virt-manager swtpm
systemctl is-enabled virtqemud.socket virtnetworkd.socket
case "$(uname -m)" in
  x86_64)  command -v qemu-system-x86_64; ls /usr/share/edk2/ovmf/OVMF_CODE*.fd ;;
  aarch64) command -v qemu-system-aarch64; ls /usr/share/edk2/aarch64/QEMU_EFI*.fd ;;
esac
( ! rpm -q gnome-system-monitor )
# One clipboard history: DMS's own (Super+V). cliphist kept a second copy nothing read.
( ! rpm -q cliphist )
( ! grep -q cliphist /etc/skel/.config/hypr/hyprland.lua )
( ! rpm -q rygel && ! rpm -q gnome-software && ! rpm -q firefox && ! rpm -q gnome-tour )
test -f /usr/share/oni-blue/hyprland/applications/oni-blue-shortcuts.desktop
# Our menu entries never run `dms` directly: DMS's process list would name DMS after them
test -x /usr/libexec/oni-blue/keyboard-help
( ! grep -rlq '^Exec=dms ' /usr/share/oni-blue/hyprland/applications/ )
test -f /etc/skel/.config/hypr/dms/outputs.lua
# No two files in /etc/skel may be the same: the repack (scripts/rechunk.sh) stores identical
# files once, as hardlinks, and useradd keeps the links. DMS writing one of its Hyprland
# files then wrote them all, and Hyprland showed config errors.
dups="$(find /etc/skel -type f -exec sha256sum {} + | sort | uniq -w64 -D)"
[ -z "$dups" ] || { echo "identical files in /etc/skel (give each its own text):"; echo "$dups"; exit 1; }
grep -q '^require("dms.outputs")$' /etc/skel/.config/hypr/hyprland.lua
# Terminal logo (ujust fastfetch): our layout parses and shows our logo, never Fedora's
test -s /usr/share/oni-blue/fastfetch/logo.png
# Account pictures (installer avatar picker): one PNG per entry in avatars.json
test "$(ls /usr/share/oni-blue/avatars/*.png | wc -l)" -eq "$(jq length /usr/share/oni-blue/avatars/avatars.json)"
test -s /usr/share/oni-blue/fastfetch/logo.txt
ff="$(fastfetch --config /etc/xdg/fastfetch/config.jsonc --pipe false -s os 2>&1)"
grep -q "ONI BLUE" <<<"$ff" || { echo "fastfetch doesn't show ONI BLUE:"; echo "$ff"; exit 1; }
# Login screen (docs/MAINTAINING.md -> Login screen): GNOME's desktop and GDM are gone;
# greetd runs DMS's greeter on Hyprland; the keyring unlocks at login (pam_oo7)
( ! rpm -q gdm gnome-shell mutter gnome-session gnome-control-center nautilus ptyxis gnome-online-accounts >/dev/null )
test ! -e /usr/share/google-chrome/extensions/gphhapmejobijbbhgpjhcjognlahblep.json   # no GNOME extension in Chrome
rpm -q greetd dux-greeter pam_oo7 oo7-daemon oo7-portal xdg-desktop-portal-gtk
test -L /etc/systemd/user/default.target.wants/oo7-daemon.service
# What the removals must leave: Flatpak (malcontent-libs), DMS and Dux Files (libtinysparql),
# file shares, thumbnails, Disks, the welcome guide's web engine
rpm -q flatpak malcontent-libs libtinysparql dux-files gvfs gvfs-smb gvfs-mtp gnome-disk-utility \
       webkitgtk6.0 libadwaita accountsservice geoclue2 gsettings-desktop-schemas
[ "$(readlink /etc/systemd/system/display-manager.service)" = /usr/lib/systemd/system/greetd.service ]
systemctl -q is-enabled greetd.service
test -L /etc/systemd/system/greetd.service.wants/oni-greeter-keyboard.service
# Our config, with the greeter's keyboard file; no backups or .rpmnew next to it
grep -qx 'command = "/usr/bin/dms-greeter --command hyprland --cache-dir /var/cache/dms-greeter -C /etc/greetd/dms-hypr.lua"' /etc/greetd/config.toml
grep -q 'no_update_news = true' /usr/share/oni-blue/hypr/greeter.lua
grep -qx 'user = "greeter"' /etc/greetd/config.toml
( ! grep -q initial_session /etc/greetd/config.toml )   # no automatic login in the image
[ "$(ls /etc/greetd)" = config.toml ]
# Fixed numbers for the login screen's users (/etc/sysusers.d)
[ "$(id -u greeter):$(id -g greeter):$(id -u greetd)" = 880:880:881 ]
# Fedora's greetd PAM file opens the keyring; nothing of ours replaces it
grep -q 'pam_oo7.so auto_start' /usr/lib/pam.d/greetd; test ! -e /etc/pam.d/greetd
# The keyboard helper: writes the file once from the installer's layout, puts -C back
# after a `dms-greeter sync`, keeps the rest of the file, and runs twice without change
(
  set -e
  t=$(mktemp -d); mkdir -p "$t/g" "$t/e"
  printf '[default_session]\nuser = "greeter"\ncommand = "/usr/bin/dms-greeter --command hyprland --cache-dir /var/cache/dms-greeter"\n\n[initial_session]\nuser = "oni"\ncommand = "x dms-greeter"\n' > "$t/g/config.toml"
  echo 'KEYMAP=de' > "$t/e/vconsole.conf"
  ONI_GREETD_DIR="$t/g" ONI_ETC_DIR="$t/e" /usr/libexec/oni-blue/greeter-keyboard >/dev/null
  grep -q 'kb_layout = "de"' "$t/g/dms-hypr.lua"
  grep -qx 'pcall(dofile, "/usr/share/oni-blue/hypr/greeter.lua")' "$t/g/dms-hypr.lua"   # no Hyprland update screen
  grep -qx "command = \"/usr/bin/dms-greeter --command hyprland --cache-dir /var/cache/dms-greeter -C $t/g/dms-hypr.lua\"" "$t/g/config.toml"
  grep -qx 'command = "x dms-greeter"' "$t/g/config.toml"
  cp "$t/g/config.toml" "$t/before"; echo 'KEYMAP=fr' > "$t/e/vconsole.conf"
  ONI_GREETD_DIR="$t/g" ONI_ETC_DIR="$t/e" /usr/libexec/oni-blue/greeter-keyboard >/dev/null
  cmp -s "$t/before" "$t/g/config.toml"; grep -q 'kb_layout = "de"' "$t/g/dms-hypr.lua"   # written once, kept
  rm -rf "$t"
)
# PIN login and TPM (docs/MAINTAINING.md -> PIN and TPM): the rules (wrong PINs, the
# window, who may ask), the login and lock screens' PAM files, and the pieces they use.
# scripts/test-pin/run.sh runs the PAM files themselves.
python3 -I /usr/libexec/oni-blue/oni-pin selftest
grep -qx 'service = "oni-greetd"' /etc/greetd/config.toml
grep -q '^auth  *substack  *greetd$' /usr/lib/pam.d/oni-greetd
grep -q 'pam_systemd_loadkey.so keyname=oni-pin$' /usr/lib/pam.d/oni-greetd
grep -q '^auth  *substack  *system-auth$' /etc/pam.d/dankshell
( ! grep -q 'BEGIN DMS' /etc/pam.d/dankshell )   # ours, so `dms auth sync` leaves it alone
for m in pam_exec pam_systemd_loadkey pam_unix pam_faildelay pam_oo7; do test -f "/usr/lib64/security/$m.so"; done
command -v keyctl systemd-cryptenroll findmnt lsblk chpasswd cryptsetup tpm2_getcap tpm2_changeauth tpm2_dictionarylockout >/dev/null
systemctl -q is-enabled oni-pin.socket oni-pin-boot.service oni-passwd.socket
# The login screen (greetd, xdm_t) may only write a socket labelled xdm_var_run_t: Fedora's
# policy gives /run/greetd*.sock that label. Else its PIN quietly fails (seen in the VM).
grep -qx 'ListenStream=/run/greetd-oni-pin.sock' /usr/lib/systemd/system/oni-pin.socket
matchpathcon -m sock_file /run/greetd-oni-pin.sock | grep ':xdm_var_run_t:' >/dev/null
( ! grep -qs '^Wants=.*tpm2.target' /usr/lib/systemd/system/oni-*.service )   # no TPM wait at every start
test ! -e /var/lib/oni-blue/pin   # nobody has a PIN in the image
test ! -e /usr/libexec/oni-blue/tpm; test ! -e /usr/lib/systemd/system/oni-tpm-enroll.service   # retired 2026-12-02
test -f /etc/xdg/quickshell/dms-plugins/oniPin/plugin.json
test -f /etc/xdg/quickshell/dms-plugins/oniPin/OniPinSettings.qml
jq -e '.oniPin.enabled == true' /etc/skel/.config/dms/plugin_settings.json >/dev/null
# The greeter's default look: links where DMS looks, to a new account's files and colors
jq -e '.colors.dark.primary | test("^#[0-9a-f]{6}$")' /usr/share/oni-blue/greeter/colors.json >/dev/null
for l in $(awk '$1 == "L" {print $7}' /usr/lib/tmpfiles.d/oni-blue-greeter.conf); do test -s "$l"; done
grep -q "^d /var/cache/dms-greeter/users 2770 greeter greeter" /usr/lib/tmpfiles.d/oni-blue-greeter.conf   # per-account greeter Sync
grep -q '^d /var/cache/dms-greeter ' /usr/lib/tmpfiles.d/dms-greeter.conf   # dux-greeter still makes the folder
# Sessions at the login screen: Oni Blue and its safe mode
grep -q '^NoDisplay=true' /usr/share/wayland-sessions/hyprland.desktop
grep -qx 'Name=ONI BLUE' /usr/share/wayland-sessions/hyprland-uwsm.desktop
grep -qx 'Exec=/usr/libexec/oni-blue/safe-mode' /usr/share/wayland-sessions/oni-blue-safe.desktop   # a session file: DesktopNames fails desktop-file-validate
[ "$(LC_ALL=C ls /usr/share/wayland-sessions)" = "$(printf 'hyprland-uwsm.desktop\nhyprland.desktop\noni-blue-safe.desktop')" ]
test -x /usr/libexec/oni-blue/safe-mode; sh -n /usr/libexec/oni-blue/safe-mode; sh -n /usr/libexec/oni-blue/safe-mode-note
grep -q 'HYPRLAND_NO_SD_TARGET=1' /usr/libexec/oni-blue/safe-mode   # no dms.service with the person's settings
( ! grep -q '\.config/hypr/hyprland' /usr/share/oni-blue/hypr/safe-mode.lua )
command -v start-hyprland notify-send busctl timedatectl localectl fwupdmgr >/dev/null
for r in timezone locale firmware reset-desktop; do grep -q "^$r" /usr/share/oni-blue/just/oni-blue.just; done
# DMS's greeter is never changed either (.claude/rules/dms.md)
test -z "$(rpm -V dux-greeter greetd | grep -v ' /etc/')"
# File previews (Dux Files): photos, video, PDF, Office
rpm -q ffmpegthumbnailer poppler-utils qt6-qtpdf bubblewrap
for t in glycin-image-rs glycin-heif gst-video-thumbnailer papers gsf-office; do test -f "/usr/share/thumbnailers/$t.thumbnailer"; done
grep -q '^NoDisplay=true' /usr/share/applications/rofi.desktop
test -f /etc/xdg/uwsm/env-hyprland
sh -n /etc/xdg/uwsm/env-hyprland
# GTK 4 apps frosted: GTK must not ask Hyprland for an empty blur area (see the file)
grep -q '^export GDK_WAYLAND_DISABLE=.*ext_background_effect_manager_v1' /etc/xdg/uwsm/env-hyprland
# Android (Waydroid) support was removed (owner, 2026-12-02); keep it out
( ! rpm -q waydroid )
test ! -e /usr/bin/oni-android; test ! -e /usr/share/oni-blue/android
grep -q 'oni-file-dialogs' /usr/share/oni-blue/hypr/rules.lua   # Dux Files' open/save dialogs float
# Wallpapers app (docs/MAINTAINING.md -> Wallpapers app)
test -x /usr/libexec/oni-blue/wallpapers; test -s /usr/share/oni-blue/wallpapers-app/shell.qml
python3 -c "import ast; ast.parse(open('/usr/libexec/oni-blue/wallpapers').read())"
desktop-file-validate /usr/share/applications/com.onitsoga.OniBlue.Wallpapers.desktop
desktop-file-validate /usr/share/applications/com.onitsoga.OniBlue.TitleBars.desktop
test -f /usr/lib/systemd/user/oni-wallpaper-next.path; test -f /usr/lib/systemd/user/oni-wallpaper-next.service
grep -q 'ConditionPathExists=%S/oni-blue/wallpaper-next.json' /usr/lib/systemd/user/oni-wallpaper-next.service   # never runs without a pending choice
# The same lock and seen list as wallpaper-any, or a deleted Any link comes back
grep -q 'wallpaper-any.seen' /usr/libexec/oni-blue/wallpapers; grep -q 'SEEN.lock' /usr/libexec/oni-blue/wallpaper-any
# Never modify DMS: wallpapers only through its IPC, and its session.json is never written
grep -q "dms_ipc('wallpaper', 'set'" /usr/libexec/oni-blue/wallpapers
( ! grep -n 'usr/share/quickshell/dms' /usr/libexec/oni-blue/wallpapers )
( ! grep -n 'write_atomic(SESSION' /usr/libexec/oni-blue/wallpapers )
# DMS's formats: the app accepts what DMS lists
for e in jpg jpeg png webp gif bmp avif jxl heif exr svg; do
    grep -q "\"$e\"" "$DMS_QML"/Common/WallpaperFormats.js || { echo "FAIL: DMS dropped .$e: update IMAGE_EXT in the wallpapers helper and wallpaper-any"; exit 1; }
    grep -q "\*\.$e[|)]" /usr/libexec/oni-blue/wallpaper-any || { echo "FAIL: wallpaper-any doesn't link .$e pictures"; exit 1; }
done
grep -q 'IpcHandler' /usr/share/oni-blue/wallpapers-app/shell.qml
# Look numbers match the installer's
grep -q 'ANY_COLOR, ANY_BRIGHT = 65, (0.22, 0.58)' /usr/libexec/oni-blue/wallpapers
# A quick run with a fake home: list, add, look, trash, restore
(
  set -e
  t=$(mktemp -d); export HOME=$t XDG_STATE_HOME=$t/s XDG_CACHE_HOME=$t/c XDG_DATA_HOME=$t/d XDG_CONFIG_HOME=$t/cfg ONI_WALLPAPERS_DMS=/bin/false
  w=/usr/libexec/oni-blue/wallpapers
  $w list | jq -e '.pictures == [] and .exists == false' >/dev/null
  $w add-builtin | jq -e '.ok' >/dev/null
  test "$(ls "$t/Pictures/Wallpapers/Dark" | wc -l)" -ge 7
  id=$($w list | jq -r '[.pictures[] | select(.look == "dark")][0].id')
  $w look any "$id" | jq -e '.ok' >/dev/null
  n=${id#Dark/}; test -L "$t/Pictures/Wallpapers/Light/$n"
  $w trash "Any/$n" > "$t/undo.json"; jq '.undo' "$t/undo.json" > "$t/u.json"
  $w restore "$t/u.json" | jq -e '.ok' >/dev/null
  test -f "$t/Pictures/Wallpapers/Any/$n"
  rm -rf "$t"
)
test -L /etc/systemd/system/timers.target.wants/oni-flatpak-update.timer
( ! grep -qx com.valvesoftware.Steam /usr/share/oni-blue/flatpaks.list )   # Steam is offered, not forced
( ! grep -qx org.mozilla.firefox /usr/share/oni-blue/flatpaks.list )   # No Firefox: GNOME Web is the browser; Firefox is one click in Bazaar
( ! grep -qx io.github.flattool.Warehouse /usr/share/oni-blue/flatpaks.list )   # retired: unmaintained, on an end-of-life runtime (flatpak-install takes it off)
# ArtCraft's source isn't offered any more (owner, 2026-12-14); flatpak-install takes it off PCs that had it
test ! -e /usr/share/flatpak/remotes.d/artcraft-oci.flatpakrepo
grep -q 'remote-delete --system artcraft-oci' /usr/libexec/oni-blue/flatpak-install
for r in /usr/share/flatpak/remotes.d/*.flatpakrepo; do [ -e "$r" ] || continue; grep -q '^GPGKey=' "$r"; done
# Keyboard shortcuts ship as DMS's own binds file
grep -q 'cycle_next' /etc/skel/.config/hypr/dms/binds.lua
# Dux Files asks for its own blur; it ships off, so turn it on (or it shows glass with no blur)
jq -e '.blurEnabled == true and .floatingWindowTransparency < 1' /etc/skel/.config/dfiles/ui-settings.json
# No stray git data in what new users get
( ! find /etc/skel -name .git | grep . >/dev/null )
test -f /usr/lib/udev/rules.d/90-oni-blue-powercap.rules
# Brightness: DMS reaches desktop monitors over DDC/CI (/dev/i2c-N, for the active session)
test -f /usr/lib/modules-load.d/oni-blue-i2c-dev.conf
udevadm verify --resolve-names=never /usr/lib/udev/rules.d/60-oni-blue-ddc.rules >/dev/null
# 3D printers and maker boards: USB serial ports for the active session, tagged before
# 73-seat-late.rules turns the tag into access (docs/MAINTAINING.md -> 3D printing)
udevadm verify --resolve-names=never /usr/lib/udev/rules.d/70-oni-blue-serial.rules >/dev/null
test -f /usr/lib/udev/rules.d/73-seat-late.rules
[[ 70-oni-blue-serial.rules < 73-seat-late.rules ]]
command -v fusermount >/dev/null    # AppImages (Cura, OrcaSlicer, Bambu Studio) mount with FUSE 2
# A downloaded AppImage opened from a browser goes to Gear Lever, not a browser (packages.txt: perl-File-MimeInfo)
cp /usr/bin/true /tmp/oni-check.AppImage
[ "$(XDG_CURRENT_DESKTOP=Hyprland xdg-mime query filetype /tmp/oni-check.AppImage)" = application/vnd.appimage ]
rm -f /tmp/oni-check.AppImage
# 3D modeling (docs/MAINTAINING.md -> 3D modeling): a 3D mouse starts spacenavd when it's
# plugged in (never at boot without one), and ujust blender-gpu sets up GPU rendering on
# AMD and Intel in a toolbox, updated daily once added
rpm -q spacenavd >/dev/null
udevadm verify --resolve-names=never /usr/lib/udev/rules.d/70-oni-blue-spacemouse.rules >/dev/null
grep -q 'SYSTEMD_WANTS}+="spacenavd.service"' /usr/lib/udev/rules.d/70-oni-blue-spacemouse.rules
( ! systemctl is-enabled spacenavd.service >/dev/null 2>&1 )
test -x /usr/libexec/oni-blue/blender-gpu; bash -n /usr/libexec/oni-blue/blender-gpu
test -L /etc/systemd/user/timers.target.wants/oni-blender-gpu-update.timer
grep -q '^blender-gpu ' /usr/share/oni-blue/just/oni-blue.just
# Mice (docs/MAINTAINING.md -> Mice): Logitech access for Solaar, ratbagd only on demand,
# Solaar's login entry only once it's installed, starter gestures that parse
rpm -q solaar-udev libratbag-ratbagd >/dev/null
grep -q 'TAG+="uaccess"' /usr/lib/udev/rules.d/42-logitech-unify-permissions.rules
test -f /usr/share/dbus-1/system-services/org.freedesktop.ratbag1.service
( ! systemctl is-enabled ratbagd.service >/dev/null 2>&1 )
grep -q '^TryExec=/var/lib/flatpak/exports/bin/io.github.pwr_solaar.solaar$' /etc/xdg/autostart/io.github.pwr_solaar.solaar.desktop
python3 -c 'import sys, yaml; r = list(yaml.safe_load_all(open(sys.argv[1]))); assert len(r) == 5 and all("MouseGesture" in x[0] and "KeyPress" in x[1] for x in r)' /usr/share/oni-blue/solaar/rules.yaml
test -x /usr/libexec/oni-blue/mouse; bash -n /usr/libexec/oni-blue/mouse
grep -q '^mouse ' /usr/share/oni-blue/just/oni-blue.just
# Work VPNs: an editor to create them, and every VPN type it offers has its plugin
command -v nm-connection-editor kinit klist >/dev/null
for v in openvpn openconnect libreswan sstp; do test -f /usr/lib/NetworkManager/VPN/nm-$v-service.name; done
# New accounts: the Oni Audio row and Brightness, in place of DMS's volume slider and
# output and input tiles (owner's layout, 2026-12-03); night light on
jq -e '[.controlCenterWidgets[].id] | index("brightnessSlider") != null and index("plugin_oniAudio") != null
       and (index("volumeSlider") == null) and (index("audioOutput") == null) and (index("audioInput") == null)' \
  /etc/skel/.config/dms/settings.json
test -f /etc/xdg/quickshell/dms-plugins/oniAudio/AudioWidget.qml
jq -e '.oniAudio.enabled == true and (.oniAudio | keys == ["enabled"])' /etc/skel/.config/dms/plugin_settings.json >/dev/null
jq -e '.nightModeEnabled and .nightModeAutoEnabled and (has("nightModeTemperature") | not)' \
  /etc/skel/.local/state/dms/session.json
# One password prompt: DMS's own (a second agent would take the session first)
( ! rpm -q hyprpolkitagent >/dev/null )
test -L /etc/systemd/user/graphical-session.target.wants/oni-ups-check.service
test -L /etc/systemd/system/multi-user.target.wants/oni-ups-boot.service
grep -q 'enable --now nut.target ' /usr/bin/oni-setup-ups   # NUT starts at boot, not only until the next restart
grep -q 'disable --now nut.target ' /usr/bin/oni-setup-ups
grep -q 'UPowerDeviceType.Ups' /etc/xdg/quickshell/dms-plugins/oniUps/OniUpsDaemon.qml   # a USB UPS shows with no setup
# Old X11 apps' tray (XEmbed -> DMS's tray): the proxy, its libraries and its service
test -x /usr/bin/xembedsniproxy; ( ! ldd /usr/bin/xembedsniproxy | grep 'not found' >/dev/null )
test -s /usr/share/licenses/xembedsniproxy/LGPL-2.1-or-later.txt
test -L /etc/systemd/user/graphical-session.target.wants/oni-xembed-tray.service
test -L /etc/systemd/user/graphical-session.target.wants/oni-dms-power-late.service
test -L /etc/systemd/user/dms.service.wants/oni-dms-relock.service; test -x /usr/libexec/oni-blue/dms-relock
grep -q 'allow_session_lock_restore = true' /usr/share/oni-blue/hypr/general.lua   # the restarted DMS may take the lock back
# Clicking a notification takes you to the app (docs/MAINTAINING.md -> Notifications)
grep -q 'misc = { focus_on_activate = true }' /usr/share/oni-blue/hypr/general.lua
grep -q 'name = "oni-x11-no-focus-steal", match = { xwayland = true }, focus_on_activate = false' /usr/share/oni-blue/hypr/rules.lua
test -f /etc/xdg/quickshell/dms-plugins/oniNotifyFocus/NotifyFocusDaemon.qml   # a button that opens its app brings it forward
grep -q 'function matches' /etc/xdg/quickshell/dms-plugins/oniNotifyFocus/NotifyMatch.js   # (scripts/test-notify-focus.js)
jq -e '.oniNotifyFocus.enabled == true' /etc/skel/.config/dms/plugin_settings.json >/dev/null
# ... and a tray icon too: its helper's matching rules (the terminal that started an app is never it)
test -x /usr/libexec/oni-blue/tray-focus
python3 -I /usr/libexec/oni-blue/tray-focus --selftest >/dev/null   # exits 1 on any failure
grep -q '/usr/libexec/oni-blue/tray-focus' /etc/xdg/quickshell/dms-plugins/oniNotifyFocus/NotifyFocusDaemon.qml
grep -q 'name = "oni-xembed-container"' /usr/share/oni-blue/hypr/rules.lua   # its box stays invisible
for f in /etc/xdg/uwsm/env-hyprland /usr/libexec/oni-blue/safe-mode; do grep -q '^export TERMINAL=' "$f"; done   # DMS falls back to xterm, not here
grep -q '^close-app)' /usr/libexec/oni-blue/privacy-apps   # Close for Flatpak apps (sandbox PID)
grep -q '^export _JAVA_AWT_WM_NONREPARENTING=' /etc/xdg/uwsm/env-hyprland   # Java windows draw
# UPS plugin starts off (no upsc polling without a UPS); its bar entry stays on, so
# oni-setup-ups only has to enable the plugin through DMS's IPC
jq -e '.oniUps.enabled == false' /etc/skel/.config/dms/plugin_settings.json
jq -e '[.barConfigs[0].rightWidgets[] | objects | select(.id=="oniUps")][0].enabled == true' \
  /etc/skel/.config/dms/settings.json
test -f /etc/xdg/quickshell/dms-plugins/oniUps/plugin.json
test -f /etc/xdg/quickshell/dms-plugins/oniLid/LidSettings.qml   # the lid, per account (docs/MAINTAINING.md -> Sleep and battery)
grep -q 'handle-lid-switch' /etc/xdg/quickshell/dms-plugins/oniLid/LidDaemon.qml
grep -q 'function plan' /etc/xdg/quickshell/dms-plugins/oniLid/LidPlan.js   # the laptop screen when the lid closes (scripts/test-lid.js)
grep -q 'Component.onDestruction' /etc/xdg/quickshell/dms-plugins/oniLid/LidDaemon.qml   # switched off, the screen comes back
test -x /usr/libexec/oni-blue/flatpak-install
test -x /usr/libexec/oni-blue/apps-status; sh -n /usr/libexec/oni-blue/apps-status
test -f /usr/lib/systemd/user/oni-apps-status.service; test -f /usr/lib/systemd/user/oni-apps-status.path
# Our user services skip the login screen: its user (greeter) runs user units too. By user,
# not group: "Sync" in DMS Settings -> Greeter puts people in the greeter group.
for u in /usr/lib/systemd/user/oni-*; do
  if grep -q '^\[Install\]' "$u"; then grep -q '^ConditionUser=!greeter$' "$u" || { echo "$u: add ConditionUser=!greeter"; exit 1; }; fi
done
( ! grep -rq 'ConditionGroup=!gdm' /usr/lib/systemd/user/ )
# Homebrew and the default browser
test -s /usr/share/homebrew.tar.zst
test -L /etc/systemd/system/multi-user.target.wants/brew-setup.service
test -L /etc/systemd/system/timers.target.wants/brew-upgrade.timer
test -L /etc/systemd/user/graphical-session.target.wants/oni-browser-setup.service
test -L /etc/systemd/user/graphical-session.target.wants/oni-web-settings-seed.service
# Game controllers for Steam's Flatpak (steam-devices)
test -f /usr/lib/udev/rules.d/60-steam-input.rules
# shortcut: kept only for installs made before 2026-12-02, delete when none are left
test -L /etc/systemd/user/timers.target.wants/oni-thorium-update.timer
# Retired 2026-12-02 (owner): GNOME Web is the one browser; any other comes from Bazaar.
# No browser list, no first-login or first-boot installs, no install-* recipes for them.
test ! -e /usr/share/oni-blue/browsers.json
test ! -e /usr/libexec/oni-blue/helium-setup
test ! -e /usr/libexec/oni-blue/wait-online
test ! -e /etc/skel/.config/net.imput.helium
test ! -e /usr/lib/systemd/system/oni-vendor-browsers-setup.service
test ! -e /etc/systemd/system/multi-user.target.wants/oni-vendor-browsers-setup.service
( ! grep -qE '^install-(helium|thorium|chrome|edge|vivaldi):' /usr/share/oni-blue/just/oni-blue.just )
( ! grep -qE 'helium-setup|wait-online|oni-blue/browsers\.json' /usr/libexec/oni-blue/browser-setup /usr/libexec/oni-blue/flatpak-install /usr/libexec/oni-blue/thorium-setup /usr/libexec/oni-blue/vendor-browser )
for x in browser-setup thorium-setup flatpak-install; do test -x "/usr/libexec/oni-blue/$x"; bash -n "/usr/libexec/oni-blue/$x"; done
# Browsers installed through Oni Blue before 2026-12-02 keep their updates and stay removable
# (shortcut: kept only for installs made before 2026-12-02, delete when none are left).
# Thorium starts through our launcher, which gives its web apps a lasting path
test -x /usr/libexec/oni-blue/thorium; sh -n /usr/libexec/oni-blue/thorium
grep -q 'CHROME_WRAPPER=/usr/libexec/oni-blue/thorium' /usr/libexec/oni-blue/thorium
# The makers' browsers (docs/MAINTAINING.md -> Browsers from their makers): never in the
# image, only updated or removed where one was installed. The tool, its list, the pinned
# keys (each file holds exactly the keys the list pins), the units and their sandbox.
VBC=/usr/share/oni-blue/vendor-browsers.json
test -x /usr/libexec/oni-blue/vendor-browser
python3 -c "import ast; ast.parse(open('/usr/libexec/oni-blue/vendor-browser').read())"
test -x /usr/libexec/oni-blue/vendor-browser-user
bash -n /usr/libexec/oni-blue/vendor-browser-user
command -v gpg gpgv rpmkeys rpm2archive curl setfiles restorecon selinuxenabled update-desktop-database gtk-update-icon-cache systemd-run pkexec >/dev/null
mv --help | grep -- '--exchange' >/dev/null   # the in-place swap (renameat2), coreutils 9.5+
jq -e '.browsers | length > 0 and all(to_entries[]; (.key | test("^[a-z0-9_-]+$")) and (.value
       | .name and .maker and .package and .key and .icon and (.desktop | length > 0)
       and (.bin | length > 0 and all(.[]; test("^[A-Za-z0-9._-]+$"))) and (.desktopAlso | type == "array")
       and (. as $v | (.commands // {}) | all(to_entries[]; (.key | IN($v.bin[])) and (.value | IN($v.bin[]))))
       and (.dir | test("^/opt/[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$"))
       and (.fingerprints | length > 0 and all(.[]; test("^[0-9A-F]{40}$")))
       and (.repos | length > 0 and all(to_entries[]; (.key | IN("x86_64", "aarch64")) and (.value | test("^https://[A-Za-z0-9./_-]+$"))))))' "$VBC" >/dev/null
vb_gnupg=$(mktemp -d)
for id in $(jq -r '.browsers | keys[]' "$VBC"); do
  key="/usr/share/oni-blue/browser-keys/$(jq -r --arg i "$id" '.browsers[$i].key' "$VBC")"
  want=$(jq -r --arg i "$id" '.browsers[$i].fingerprints | sort | join(" ")' "$VBC")
  got=$(GNUPGHOME=$vb_gnupg gpg --batch --with-colons --show-keys "$key" \
        | awk -F: '$1 == "pub" {p = 1; next} $1 == "fpr" && p {print $10; p = 0} $1 == "sub" {p = 0}' | sort | paste -sd' ')
  [ "$got" = "$want" ] || { echo "FAIL: $key holds [$got], $VBC pins [$want]" >&2; exit 1; }
done
rm -rf "$vb_gnupg"
[ "$(/usr/libexec/oni-blue/vendor-browser status --json | jq -c .)" = "{}" ]   # none installed: it does nothing
( ! /usr/libexec/oni-blue/vendor-browser install chrome 2>/dev/null )         # and never installs one
for r in remove-helium remove-thorium remove-chrome remove-edge remove-vivaldi browsers; do
  grep -q "^$r:" /usr/share/oni-blue/just/oni-blue.just
done
for u in oni-vendor-browsers.service; do
  f=/usr/lib/systemd/system/$u
  for l in ProtectSystem=strict ProtectHome=yes PrivateTmp=yes NoNewPrivileges=yes RestrictSUIDSGID=yes \
           'ReadWritePaths=/var/opt /var/usrlocal/bin /var/usrlocal/share' StateDirectory=oni-blue/vendor-browsers \
           CacheDirectory=oni-blue/vendor-browsers 'CapabilityBoundingSet=CAP_DAC_READ_SEARCH CAP_SYS_PTRACE' \
           SystemCallFilter=@system-service SystemCallErrorNumber=EPERM Environment=ONI_VENDOR_BROWSER_SANDBOX=1; do
    grep -qx "$l" "$f" || { echo "FAIL: $u lost $l" >&2; exit 1; }
    # ujust runs get the same sandbox (SANDBOX in the tool)
    case "$l" in Environment=*) ;; *) grep -qF "'$l'" /usr/libexec/oni-blue/vendor-browser || { echo "FAIL: vendor-browser's SANDBOX lacks $l" >&2; exit 1; } ;; esac
  done
done
grep -q '^Type=oneshot$' /usr/lib/systemd/system/oni-vendor-browsers.service       # nothing stays running
test -L /etc/systemd/system/timers.target.wants/oni-vendor-browsers.timer
# Its two /usr/local folders exist before it runs
grep -qx 'd /var/usrlocal/bin 0755 root root -' /usr/lib/tmpfiles.d/oni-vendor-browsers.conf
grep -qx 'd /var/usrlocal/share 0755 root root -' /usr/lib/tmpfiles.d/oni-vendor-browsers.conf
grep -qx 'TimeoutStartSec=4h' /usr/lib/systemd/system/oni-vendor-browsers.service
grep -qF "'RuntimeMaxSec=4h'" /usr/libexec/oni-blue/vendor-browser
test -L /etc/systemd/user/timers.target.wants/oni-vendor-browsers-notice.timer
test -f /usr/lib/systemd/user/oni-vendor-browsers-notice.service
for p in google-chrome-stable microsoft-edge-stable vivaldi-stable brave-browser; do ( ! rpm -q "$p" >/dev/null ); done
for d in google microsoft vivaldi; do test ! -e "/var/opt/$d"; done
# Chrome and Edge expect Arial and Times New Roman: Liberation fonts stand in (their RPMs ask
# for liberation-fonts; we don't install the RPM, so check the fonts are there)
[ "$(fc-match -f '%{family[0]}' Arial)" = "Liberation Sans" ]
[ "$(fc-match -f '%{family[0]}' 'Times New Roman')" = "Liberation Serif" ]
# Tailscale isn't in the image: `ujust install-tailscale` adds it from Tailscale's own repo
grep -q '^install-tailscale' /usr/share/oni-blue/just/oni-blue.just
( ! rpm -q tailscale )
# Added by ujust only, never shipped (docs/MAINTAINING.md -> ujust install commands)
for r in install-docker install-vscode install-codecs channel ssh; do grep -q "^$r " /usr/share/oni-blue/just/oni-blue.just; done
( ! rpm -q moby-engine ); ( ! rpm -q code )
( ! rpm -q libavcodec-freeworld ); ( ! grep -rqis '^\[rpmfusion-free' /etc/yum.repos.d/ )   # patented codecs: opt-in only (owner, 2026-12-15)
test -f /usr/share/distribution-gpg-keys/rpmfusion/RPM-GPG-KEY-rpmfusion-free-fedora-"$(rpm -E %fedora)"   # install-codecs' key
# Photoshop, GIMP and camera RAW thumbnails (docs/MAINTAINING.md -> File previews)
test -x /usr/libexec/oni-blue/magick-thumbnailer
for k in psd xcf raw; do grep -q "^Exec=/usr/libexec/oni-blue/magick-thumbnailer $k %i %o %s$" /usr/share/thumbnailers/oni-$k.thumbnailer; done
magick -list format | grep '^ *DNG .*r' >/dev/null   # LibRaw coder for camera RAW
( ! systemctl -q is-enabled sshd.service )   # SSH stays off until ujust ssh on (owner, 2026-12-01)
# install-docker layers Fedora's own Docker build under these names (Fedora 45: recheck
# them with dnf repoquery after a Fedora upgrade)
grep -q 'pkgs="moby-engine docker-compose docker-buildx"' /usr/share/oni-blue/just/oni-blue.just
test -x /usr/libexec/oni-blue/self-test; bash -n /usr/libexec/oni-blue/self-test   # used by scripts/vm-check.sh
test -L /etc/systemd/user/timers.target.wants/oni-ai-apps-update.timer
# Ollama and the AI Tools app (docs/MAINTAINING.md -> AI tools): per account, never on for all
test -L /etc/systemd/user/timers.target.wants/oni-ollama-update.timer
( ! systemctl --global -q is-enabled oni-ollama.service )
test -x /usr/libexec/oni-blue/ollama-update; bash -n /usr/libexec/oni-blue/ollama-update
command -v zstd flock >/dev/null                      # ollama-update unpacks .tar.zst
test -x /usr/libexec/oni-blue/ai-tools; /usr/libexec/oni-blue/ai-tools list >/dev/null
command -v gpg update-desktop-database setsid xdg-terminal-exec >/dev/null    # ai-tools: checks, menu entries, Devin, agents in the terminal
# The AI Tools window: type to find a tool, click to install, open or remove it. It reads
# `ai-tools list --json`; changes run ai-tools, its lines through stdbuf; desktop apps open with gio
test -x /usr/libexec/oni-blue/ai-tools-app
bash -n /usr/libexec/oni-blue/ai-tools-app
test -s /usr/share/oni-blue/ai-tools-app/shell.qml
command -v qs jq stdbuf gio >/dev/null
# Each tool: a group the window knows, and at least one form (command line, desktop app,
# code editor); the four groups all there, with their logos. Each says what it does and
# what you need, links to its pages, and each form says how it installs (facts.json, how())
HOME=/tmp/aitools /usr/libexec/oni-blue/ai-tools list --json | jq -e 'length > 20
  and all(.[]; (.group | IN("assistants", "coding", "managers", "local")) and (.cli or .app or .editor)
    and (.cli == null or (.cli.id and .cli.cmd)) and ([.app, .editor][] | . == null or .id)
    and .about != "" and .needs != "" and (.site != "" or .code != "")
    and ([.cli, .app, .editor][] | . == null or ((.how.method | length > 0) and (.how.where | length > 0))))
  and ([.[].group] | unique == ["assistants", "coding", "local", "managers"])
  and ([.[] | select(.logo != "")] | length > 20)' >/dev/null
HOME=/tmp/aitools /usr/libexec/oni-blue/ai-tools info hermes | grep 'hermes-agent.nousresearch.com' >/dev/null
rm -rf /tmp/aitools
grep -qx 'Exec=/usr/libexec/oni-blue/ai-tools-app' /usr/share/applications/com.onitsoga.OniBlue.AiTools.desktop
desktop-file-validate /usr/share/applications/com.onitsoga.OniBlue.AiTools.desktop
for r in install-ollama ai; do grep -q "^$r " /usr/share/oni-blue/just/oni-blue.just; done
# Tab completion for ujust (fish and bash): every choice it offers still exists, and fish
# finds it (ujust-complete --check names what's missing)
/usr/libexec/oni-blue/ujust-complete --check
test -f /usr/share/bash-completion/completions/ujust; bash -n /usr/share/bash-completion/completions/ujust
mkdir -p /tmp/fishcheck
HOME=/tmp/fishcheck fish -c 'complete -C "ujust dictation "' 2>/dev/null | grep -x status >/dev/null
HOME=/tmp/fishcheck fish -c 'complete -C "ujust dict"' 2>/dev/null | grep '^dictation	Dictation' >/dev/null
rm -rf /tmp/fishcheck
# Dictation (Voxtype): x86 only, trimmed, off until turned on, its own hotkey off
test -x /usr/libexec/oni-blue/dictation; bash -n /usr/libexec/oni-blue/dictation
grep -q '^dictation ' /usr/share/oni-blue/just/oni-blue.just
grep -q '"ALT + SPACE".*dictation toggle' /etc/skel/.config/hypr/dms/binds.lua
grep -q 'define_submap, "oni-dictation"' /usr/share/oni-blue/hypr/general.lua    # no shortcuts while it types
grep -q 'has_alt_space' /usr/share/oni-blue/hypr/general.lua    # Alt+Space for accounts made before dictation
# Dictation in the launcher (it offers to turn it on); no Voxtype on ARM yet, so hidden there
D=/usr/share/applications/com.onitsoga.OniBlue.Dictation.desktop
[ "$(uname -m)" = x86_64 ] || sed -i '/^\[Desktop Entry\]$/a NoDisplay=true' "$D"
desktop-file-validate "$D"
grep -qx 'Exec=/usr/libexec/oni-blue/dictation open' "$D"
if [ "$(uname -m)" = x86_64 ]; then
  # Voxtype's own settings app and Meetings stay out of the launcher (build-packages.sh)
  grep -q '^NoDisplay=true' /usr/share/applications/voxtype-configure.desktop
  grep -q '^NoDisplay=true' /usr/share/applications/voxtype-meetings.desktop
  voxtype --version | grep '^voxtype ' >/dev/null
  # No notification after each dictation (owner, 2026-12-08); older own copies lose it once
  grep -qx 'on_transcription = false' /etc/voxtype/config.toml
  grep -qx 'on_no_speech = true' /etc/voxtype/config.toml
  grep -qx 'ExecStartPre=-/usr/libexec/oni-blue/dictation prepare' /usr/lib/systemd/user/voxtype.service.d/oni-blue.conf
  # The lighter English model (owner, 2026-12-08), as Voxtype reads it; live typing off
  # until Voxtype types the last words at stop (build-packages.sh)
  [ "$(voxtype config get whisper.model)" = tiny.en ]; [ "$(voxtype config get whisper.streaming)" = false ]
  test -x /usr/lib/voxtype/voxtype-avx2; test -f /usr/lib/systemd/user/voxtype.service
  for p in cuda-12 cuda-13 migraphx voxtype-avx512 voxtype-vulkan voxtype-baseline; do
    test ! -e /usr/lib/voxtype/$p || { echo "FAIL: /usr/lib/voxtype/$p should be left out" >&2; exit 1; }
  done
  [ "$(du -sm /usr/lib/voxtype | cut -f1)" -lt 150 ] || { echo "FAIL: /usr/lib/voxtype grew past 150 MB" >&2; exit 1; }
  ( ! systemctl --global -q is-enabled voxtype.service )    # starts only once turned on
  HOME=/tmp/vt XDG_RUNTIME_DIR=/tmp/vt voxtype config get hotkey.enabled | grep -x false >/dev/null
  grep -qx 'pre_output_command = "/usr/libexec/oni-blue/dictation typing"' /etc/voxtype/config.toml
  grep -qx 'post_output_command = "/usr/libexec/oni-blue/dictation typed"' /etc/voxtype/config.toml
  rm -rf /tmp/vt
fi
test -L /etc/systemd/user/timers.target.wants/oni-flatpak-update-user.timer
grep -q -- '--user' /usr/lib/systemd/user/oni-flatpak-update-user.service
# Accounts (DMS Settings -> Users & accounts) and Homebrew's owner (docs/MAINTAINING.md -> Accounts)
grep -q '^homebrew-owner ' /usr/share/oni-blue/just/oni-blue.just
grep -q '^SUB_UID_COUNT' /etc/login.defs   # DMS's useradd gives new accounts toolbox's container ids
# Self-protection
test -L /etc/systemd/system/multi-user.target.wants/greenboot-healthcheck.service
test -x /etc/greenboot/check/required.d/10-oni-blue-desktop.sh
grep -q '01_repository_dns_check' /etc/greenboot/greenboot.conf   # offline boots must not roll back
for t in btrfs-scrub oni-disk-guard rpm-ostreed-automatic; do test -L "/etc/systemd/system/timers.target.wants/$t.timer"; done
for t in oni-disk-watch oni-housekeeping; do test -L "/etc/systemd/user/timers.target.wants/$t.timer"; done
grep -q '^BTRFS_SCRUB_MOUNTPOINTS="auto"' /etc/sysconfig/btrfsmaintenance
grep -q 'smart-warn' /etc/smartmontools/smartd.conf
grep -q '^AutomaticUpdatePolicy=stage' /etc/rpm-ostreed.conf
ujust --summary | grep 'check-health' >/dev/null; ujust --summary | grep 'clean-system' >/dev/null
# App downloads must never hold up boot (the desktop waits for boot to finish)
grep -q '^Type=exec$' /usr/lib/systemd/system/oni-flatpak-install.service
# DMS plugins must be real files, never links into another system
# No plugins in the home folder: ours are system plugins (below)
test ! -e /etc/skel/.config/dms/plugins
( ! find /etc/xdg/quickshell/dms-plugins -type l | grep . >/dev/null )
# Oni Blue's own plugins: DMS's system plugin folder, so they update with the OS
# and DMS skips its git update check. Home-folder plugins are off by policy
# (/usr/share/dms/cli-policy.json; `ujust dms-plugins on` writes /etc/dms/ to allow them).
test -f /etc/xdg/quickshell/dms-plugins/titleBars/plugin.json
test -f /etc/xdg/quickshell/dms-plugins/windowTransparency/plugin.json
# Window opacity and blur are DMS's (Settings → Hyprland, Theme → Surfaces). Ours must
# not set them, or DMS's slider stops working (owner, 2026-11-29). The bar button only
# sets DMS's own key; docs/MAINTAINING.md → "Frosted glass (handed to DMS)". Exceptions:
# games (always solid) and the tray proxy's box (never seen, not a window you use).
( ! grep -Eq 'active_opacity|inactive_opacity|blur *= *\{' /usr/share/oni-blue/hypr/general.lua )
[ -z "$(grep -E 'opacity *=|opaque *=|no_blur|blur *= *true' /usr/share/oni-blue/hypr/rules.lua | grep -v 'namespace = "rofi"' | grep -v 'name = "oni-games"' | grep -v 'name = "oni-xembed-container"' || true)" ]
( ! grep -q 'toggle-window-opacity\|hyprctl' /etc/xdg/quickshell/dms-plugins/windowTransparency/WindowTransparencyWidget.qml )
test ! -e /usr/bin/toggle-window-opacity
# Light or dark and Window transparency: tiles in quick settings (owner's layout, 2026-12-03)
test -f /etc/xdg/quickshell/dms-plugins/oniLightDark/plugin.json
jq -e '.oniLightDark.enabled == true' /etc/skel/.config/dms/plugin_settings.json >/dev/null
jq -e '[.controlCenterWidgets[].id] | index("plugin_oniLightDark") != null and index("plugin_windowTransparency") != null' \
   /etc/skel/.config/dms/settings.json >/dev/null
# Resize on any window edge: DMS's own setting (its layout.lua would undo ours)
jq -e '.hyprlandResizeOnBorder == true' /etc/skel/.config/dms/settings.json >/dev/null
# Updates never rewrite DMS settings (owner, 2026-11-29). DMS's files are seeded once
# from /etc/skel; the installer sets the new account's choices once. On the system,
# only these may name DMS's settings files: oni-setup-ups (writes, only when the user
# runs it), self-test (reads), oni-wallpaper-next.path (watches session.json for a
# mode switch; never writes), hyprbars-toggle (reads floatingWindowTitleBars) and
# oni-blue.just (`ujust privacy` reads the night light keys), ram-saver (reads /etc/skel's
# values; writes a new account's files only from the installer, before DMS ever runs;
# otherwise only DMS's IPC), dock-pins (reads the pins in session.json; writes only its
# own hidden entries in ~/.local/share/applications) and oni-apps-rescan.path (watches
# session.json so dock-pins sees a new pin; never writes). A new one must be added
# here on purpose. Only our
# own files count: one a package owns (DMS's own /usr/bin/dms) is skipped.
dms_touch=$(grep -rlE 'dms/(settings|plugin_settings|session)\.json' /usr/bin /usr/libexec/oni-blue \
    /usr/lib/systemd /etc/profile.d /etc/xdg/autostart /usr/share/oni-blue/just 2>/dev/null \
    | while read -r f; do rpm -qf "$f" >/dev/null 2>&1 || echo "$f"; done | sort | tr '\n' ' ')
[ "$dms_touch" = "/usr/bin/hyprbars-toggle /usr/bin/oni-setup-ups /usr/lib/systemd/user/oni-apps-rescan.path /usr/lib/systemd/user/oni-wallpaper-next.path /usr/libexec/oni-blue/dock-pins /usr/libexec/oni-blue/ram-saver /usr/libexec/oni-blue/self-test /usr/share/oni-blue/just/oni-blue.just " ] \
    || { echo "FAIL: unexpected file names DMS's settings files: $dms_touch" >&2; exit 1; }
jq -e '.disable_user_plugins == true and .disable_registries == true' /usr/share/dms/cli-policy.json >/dev/null
test ! -e /etc/dms/cli-policy.json   # the user's override; never shipped
# Emoji picker: plugin, its data, typing, and the Super+. bind
test -f /etc/xdg/quickshell/dms-plugins/oniEmoji/plugin.json
test -s /usr/share/unicode/emoji/emoji-test.txt; command -v wtype
grep -q '"SUPER + period", hl.dsp.exec_cmd("oni-launcher emoji")' /etc/skel/.config/hypr/dms/binds.lua
# Touchpad gestures: the Gestures plugin (on for new accounts) and gestures.lua, which
# reads its choices; three fingers up opens the overview by default. None are left in
# the seeded binds file, where they'd be skipped anyway.
test -f /etc/xdg/quickshell/dms-plugins/oniGestures/plugin.json
test -f /etc/xdg/quickshell/dms-plugins/oniGestures/GesturesSettings.qml
jq -e '.oniGestures.enabled == true' /etc/skel/.config/dms/plugin_settings.json >/dev/null
grep -q 'swipe3up = "overview"' /usr/share/oni-blue/hypr/gestures.lua
grep -q 'oni-blue/hypr/gestures.lua' /usr/share/oni-blue/hypr/general.lua
( ! grep -q '^hl.gesture' /etc/skel/.config/hypr/dms/binds.lua )
# Presets app (oniPresets, card ONI-178): a dash tab and launcher entry. The helper does
# the work through DMS only (dms keybinds, DMS's settings IPC, the Gestures plugin's IPC).
# The shipped presets pass its allowlist. "Use ⌘ in apps" is ordinary DMS keybinds
# that run cmd-key (no Lua of ours binds keys behind DMS's back). Windows-style gestures
# can switch apps. Every DMS language, with the same strings.
P=/etc/xdg/quickshell/dms-plugins/oniPresets
test -f $P/plugin.json; test -f $P/PresetsTab.qml
jq -e '.oniPresets.enabled == true' /etc/skel/.config/dms/plugin_settings.json >/dev/null
test -x /usr/libexec/oni-blue/presets
/usr/libexec/oni-blue/presets validate /usr/share/oni-blue/presets/presets.json >/dev/null
test -x /usr/libexec/oni-blue/cmd-key
( ! grep -rq 'cmd-keys' /usr/share/oni-blue/hypr/ )
test ! -e /usr/share/oni-blue/hypr/cmd-keys.lua
sh -n /usr/libexec/oni-blue/cmd-key
test -x /usr/libexec/oni-blue/keys
sh -n /usr/libexec/oni-blue/keys
grep -q 'switchApps' /usr/share/oni-blue/hypr/gestures.lua
# The gesture choices live in three places (plugin, its page, the presets helper): one list
python3 - <<'PY'
import re, runpy
D = '/etc/xdg/quickshell/dms-plugins/oniGestures/'
plugin = {k: set(re.findall(r'"(\w+)"', v)) for k, v in
          re.findall(r'"(\w+)": \[([^\]]*)\]', open(D + 'Gestures.qml').read().split('allowed:')[1].split('})')[0])}
page = {k: set(re.findall(r'value: "(\w+)"', v)) for k, v in
        re.findall(r'settingKey: "(\w+)"(.*?)(?=settingKey:|$)', open(D + 'GesturesSettings.qml').read(), re.S)}
helper = {k: set(v) for k, v in runpy.run_path('/usr/libexec/oni-blue/presets', run_name='probe')['GESTURES'].items()}
for k in plugin:
    assert plugin[k] == page.get(k) == helper.get(k), 'gesture %s: plugin %s, page %s, presets %s' % (k, plugin[k], page.get(k), helper.get(k))
assert set(plugin) == set(helper), 'gesture keys differ'
PY
grep -q 'target: "oniGestures"' /etc/xdg/quickshell/dms-plugins/oniGestures/Gestures.qml
desktop-file-validate /usr/share/applications/com.onitsoga.OniBlue.Presets.desktop
ref=$(jq -c keys $P/translations/de.json)
for l in ar bg de eo es fa fr he hu id it ja ko nl pl pt ru sv tr uk vi zh_CN zh_TW; do
    [ "$(jq -c keys $P/translations/$l.json)" = "$ref" ] || { echo "FAIL: oniPresets/translations/$l.json" >&2; exit 1; }
    jq -e 'has("Switch apps")' /etc/xdg/quickshell/dms-plugins/oniGestures/translations/$l.json >/dev/null
done
unset P ref
# Its first-login step runs only with the installer's marker, never from /etc/skel
test -L /etc/systemd/user/graphical-session.target.wants/oni-presets-first-apply.service
grep -q '^ConditionPathExists=%h/.local/state/oni-blue/presets-pending$' /usr/lib/systemd/user/oni-presets-first-apply.service
grep -q '^ConditionPathExists=!/usr/libexec/oni-blue/oni-install$' /usr/lib/systemd/user/oni-presets-first-apply.service
test ! -e /etc/skel/.local/state/oni-blue/presets-pending
jq -e '.touchpadNaturalScroll == false and .touchpadClickMethod == "clickfinger"' /etc/skel/.config/dms/settings.json >/dev/null
jq -e '.launcherStyle == "full"' /etc/skel/.config/dms/settings.json >/dev/null
# Frosted glass on the bar and DMS panels (owner, 2026-11-29). The owner's DMS look
# (2026-11-30): the connected screen frame on, windows see-through at 87%
jq -e '.blurEnabled == true and .frameEnabled == true and .hyprlandWindowOpacity == 87' /etc/skel/.config/dms/settings.json >/dev/null
jq -e '.windowTransparency.seeThroughOpacity == 87' /etc/skel/.config/dms/plugin_settings.json >/dev/null
# The weather's location is the installer's privacy question, never a default
jq -e 'has("useAutoLocation") | not' /etc/skel/.config/dms/settings.json >/dev/null
jq -e '.oniEmoji.enabled == true' /etc/skel/.config/dms/plugin_settings.json
# Settings → Plugins lists switched-off plugins too (owner, 2026-11-30): DMS's own default
# since 2.2. If DMS goes back to "enabled", seed .cache/dms/cache.json again (dms.md allows it)
grep -q 'property string pluginViewFilter: "all"$' "$DMS_QML"/Common/CacheData.qml
# Wisp (shortcut feedback): a system DMS plugin, on for new accounts
test -f /etc/xdg/quickshell/dms-plugins/wisp/plugin.json
jq -e .wisp.enabled /etc/skel/.config/dms/plugin_settings.json >/dev/null
grep -q __oni_wisp /usr/share/oni-blue/hypr/general.lua
test -f /etc/xdg/quickshell/dms-plugins/oniColorPicker/plugin.json
jq -e .oniColorPicker.enabled /etc/skel/.config/dms/plugin_settings.json >/dev/null
grep -q 'oni-color-picker pick' /etc/skel/.config/hypr/dms/binds.lua
# Privacy controls (ONI-209): in the bar instead of DMS's privacy indicator, for new
# accounts. Camera off: WirePlumber hook ("wanted", so it can never stop sound), the
# black picture, a root helper only through polkit at its exact path, and the udev rule.
test -f /etc/xdg/quickshell/dms-plugins/oniPrivacy/plugin.json
jq -e .oniPrivacy.enabled /etc/skel/.config/dms/plugin_settings.json >/dev/null
jq -e '[.barConfigs[0] | .leftWidgets, .centerWidgets, .rightWidgets | .[]? | if type == "object" then .id else . end]
       | index("oniPrivacy") != null' /etc/skel/.config/dms/settings.json >/dev/null
# DMS's privacy indicator stays in the list but off (owner's layout), so it's one switch away
jq -e '[.barConfigs[0] | .leftWidgets, .centerWidgets, .rightWidgets | .[]? | objects | select(.id == "privacyIndicator") | .enabled] | all(. == false)' \
   /etc/skel/.config/dms/settings.json >/dev/null
# Bar menus open on a click, not on hover (owner, 2026-12-20), with DMS's key still there
jq -e '[.barConfigs[].hoverPopouts] | all(. == false)' /etc/skel/.config/dms/settings.json >/dev/null
grep -q '^ *hoverPopouts: false,$' "$DMS_QML"/Common/settings/SettingsSpec.js
test -f /usr/share/wireplumber/scripts/oni/camera-off.lua
grep -q 'custom.oni-privacy = required' /usr/share/wireplumber/wireplumber.conf.d/60-oni-camera-off.conf
( ! grep -q 'custom.oni-camera-off = required' /usr/share/wireplumber/wireplumber.conf.d/60-oni-camera-off.conf )
gst-inspect-1.0 pipewiresink >/dev/null; gst-inspect-1.0 videotestsrc >/dev/null
grep -q '<annotate key="org.freedesktop.policykit.exec.path">/usr/libexec/oni-blue/camera</annotate>' \
    /usr/share/polkit-1/actions/com.onitsoga.oniblue.camera.policy
python3 -c "import xml.dom.minidom as m; m.parse('/usr/share/polkit-1/actions/com.onitsoga.oniblue.camera.policy')"
udevadm verify --resolve-names=never /usr/lib/udev/rules.d/70-oni-camera-off.rules
/usr/libexec/oni-blue/camera status | jq -e '.off == false' >/dev/null
( ! PKEXEC_UID=1000 /usr/libexec/oni-blue/camera status 2>/dev/null )
( ! PKEXEC_UID=1000 /usr/libexec/oni-blue/camera detach 1-1:1.0 2>/dev/null )
test -f /usr/lib/systemd/user/oni-camera-off.service
# Web apps: labeled by browser and profile in the launcher (oniWebApps), on for new
# accounts. It reads the browser picker's scan, so that flag must be there.
test -f /etc/xdg/quickshell/dms-plugins/oniWebApps/plugin.json
test -f /etc/xdg/quickshell/dms-plugins/oniWebApps/OniWebApps.qml
test -f /etc/xdg/quickshell/dms-plugins/oniWebApps/OniWebAppsSettings.qml
jq -e .oniWebApps.enabled /etc/skel/.config/dms/plugin_settings.json >/dev/null
# It waits for DMS's session file through two of DMS's inner names: a rename would stop it quietly
grep -q 'property bool _hasLoaded' "$DMS_QML"/Common/SessionData.qml; grep -q 'property bool _parseError' "$DMS_QML"/Common/SessionData.qml
# It writes only through these DMS setters, so DMS stays the only writer of session.json
for f in hideApp showApp setAppOverride clearAppOverride; do grep -q "function $f" "$DMS_QML"/Common/SessionData.qml; done
# Kernel free-memory reserve (ONI-133): our value, overridable from /etc/sysctl.d
grep -qx 'vm.min_free_kbytes = 16384' /usr/lib/sysctl.d/60-oni-blue-memory.conf
# --- Low memory: the desktop stays usable when RAM runs out (docs/MAINTAINING.md -> Low memory)
# Kernel: swap tuned for zram, no boosted reclaim, the thrash guard (MGLRU min_ttl), and a
# kernel that has MGLRU on and zram's zstd built in (zram would fail without it)
grep -qx 'vm.swappiness = 180' /usr/lib/sysctl.d/60-oni-blue-memory.conf
grep -qx 'vm.watermark_boost_factor = 0' /usr/lib/sysctl.d/60-oni-blue-memory.conf
grep -qxF 'w- /sys/kernel/mm/lru_gen/min_ttl_ms - - - - 1000' /usr/lib/tmpfiles.d/oni-blue-mglru.conf
for c in /usr/lib/modules/*/config; do grep -qx 'CONFIG_LRU_GEN_ENABLED=y' "$c"; grep -qx 'CONFIG_ZRAM_BACKEND_ZSTD=y' "$c"; done
# zram: our file over the one from Fedora's defaults package. The package stays, so its own
# off switch (rpm-ostree override remove zram-generator-defaults) still deletes the file.
rpm -q zram-generator zram-generator-defaults >/dev/null
[ "$(rpm -qf --qf '%{NAME}' /usr/lib/systemd/zram-generator.conf)" = zram-generator-defaults ]
grep -qxF 'zram-size = max(min(ram, 8192), min(ram / 2, 16384))' /usr/lib/systemd/zram-generator.conf
grep -qx 'compression-algorithm = zstd' /usr/lib/systemd/zram-generator.conf
# /tmp is RAM: clean files unused for 3 days, not 10. Edited in systemd's own file, so a
# person's /etc/tmpfiles.d/tmp.conf still replaces it; stops if systemd changes the line.
grep -qxF 'q /tmp 1777 root root 10d' /usr/lib/tmpfiles.d/tmp.conf
sed -i 's|^q /tmp 1777 root root 10d$|q /tmp 1777 root root 3d|' /usr/lib/tmpfiles.d/tmp.conf
grep -qxF 'q /tmp 1777 root root 3d' /usr/lib/tmpfiles.d/tmp.conf; grep -qxF 'q /var/tmp 1777 root root 30d' /usr/lib/tmpfiles.d/tmp.conf
for l in 'x /tmp/*/SingletonCookie' 'x /tmp/.*/SingletonCookie' 'x /tmp/hsperfdata_*'; do grep -qxF "$l" /usr/lib/tmpfiles.d/oni-blue-tmp.conf; done   # what running apps still use
# The active user's session keeps 1280M of RAM (uresourced; Fedora's 250M), capped at 10% of
# RAM. A whole number: uresourced reads "1.25G" as 0. Without its two weights it drops the
# whole setting. An /etc file: a person's own edit wins in the update's merge.
grep -qx 'MemoryMin=250M' /etc/uresourced.conf
sed -i 's/^MemoryMin=250M$/MemoryMin=1280M/' /etc/uresourced.conf
grep -qx 'MemoryMin=1280M' /etc/uresourced.conf; grep -qx 'CPUWeight=500' /etc/uresourced.conf; grep -qx 'IOWeight=500' /etc/uresourced.conf
systemctl -q is-enabled uresourced.service
# The shell in session.slice with its own floor, the compositor's floor (uwsm runs it in
# session.slice), oomd out of the session, no whole-app swap closes, one process per close
grep -qx 'Slice=session.slice' /usr/lib/systemd/user/dms.service.d/30-oni-memory.conf
grep -qx 'MemoryMin=384M' /usr/lib/systemd/user/dms.service.d/30-oni-memory.conf
grep -qx 'RestartSteps=5' /usr/lib/systemd/user/dms.service.d/30-oni-memory.conf; grep -qx 'RestartMaxDelaySec=10s' /usr/lib/systemd/user/dms.service.d/30-oni-memory.conf
grep -qx 'MemoryMin=256M' /usr/lib/systemd/user/wayland-wm@.service.d/30-oni-memory.conf
grep -qx 'Slice=session.slice' /usr/lib/systemd/user/wayland-wm@.service
for s in -.slice session.slice; do grep -qx 'ManagedOOMMemoryPressure=auto' "/usr/lib/systemd/user/$s.d/50-oni-oomd.conf"; done
grep -qx 'ManagedOOMSwap=auto' /usr/lib/systemd/user/app.slice.d/50-oni-oomd.conf
grep -qx 'DefaultOOMPolicy=continue' /usr/lib/systemd/user.conf.d/50-oni-blue.conf
# systemd applies drop-ins by file name, last wins: Fedora's oomd files must sort before ours
test -f /usr/lib/systemd/user/slice.d/10-oomd-per-slice-defaults.conf
[ "$(ls /usr/lib/systemd/user/slice.d /usr/lib/systemd/user/app.slice.d /usr/lib/systemd/user/session.slice.d /usr/lib/systemd/user/-.slice.d | grep '\.conf$' | sort | tail -n1)" = 50-oni-oomd.conf ]
# A notice says which app was closed: it follows the person's own journal (no group needed)
# and names the app from its menu entry with GioUnix, in the person's language
test -x /usr/libexec/oni-blue/oom-notice; bash -n /usr/libexec/oni-blue/oom-notice
test -L /etc/systemd/user/graphical-session.target.wants/oni-oom-notice.service
grep -qx 'Slice=session.slice' /usr/lib/systemd/user/oni-oom-notice.service
grep -q 'MESSAGE_ID=fe6faa94e7774663a0da52717891d8ef MESSAGE_ID=d989611b15e44c9dbf31e3c81256e4ed' /usr/libexec/oni-blue/oom-notice
[ "$(HOME=/nonexistent LANG=de_DE.UTF-8 python3 -B -I /usr/libexec/oni-blue/oom-notice-app app.slice 'app-dms-com.onitsoga.OniBlue.Wallpapers-mxqttkx4xarb.scope' | cut -f2,3)" = "$(printf 'com.onitsoga.OniBlue.Wallpapers.desktop\tHintergrundbilder')" ]
# Oni Blue's fonts (DMS settings, GTK and fontconfig defaults name them)
fc-cache -f >/dev/null
for f in "Atkinson Hyperlegible Next" "Atkinson Hyperlegible Mono" "IBM Plex Sans Light"; do [ -n "$(fc-list "$f" family)" ]; done
[ "$(fc-match -f '%{family[0]}' sans-serif)" = "Atkinson Hyperlegible Next" ]
[ "$(fc-match -f '%{family[0]}' monospace)" = "Atkinson Hyperlegible Mono" ]
grep -q -- '--web-apps-json' /usr/libexec/oni-blue/browser-picker
# Default apps under Hyprland: images open in Loupe, not the browser
grep -q "^image/png=org.gnome.Loupe.desktop" /usr/share/applications/hyprland-mimeapps.list
# PDFs: Oni Blue's own PDF Viewer (WebKitGTK with PDF.js), not the browser
grep -qx "application/pdf=com.onitsoga.OniBlue.PdfViewer.desktop" /usr/share/applications/hyprland-mimeapps.list
grep -qx "application/vnd.openxmlformats-officedocument.wordprocessingml.document=org.gnome.FileRoller.desktop" /usr/share/applications/hyprland-mimeapps.list
# A desktop-specific list may only set defaults (GLib ignores other groups and warns)
[ "$(grep '^\[' /usr/share/applications/hyprland-mimeapps.list)" = "[Default Applications]" ]
# Default terminal: DMS Settings → Default apps reads ~/.config/xdg-terminals.list
rpm -q xdg-terminal-exec
grep -qx "com.mitchellh.ghostty.desktop" /etc/skel/.config/xdg-terminals.list
grep -qx "com.mitchellh.ghostty.desktop" /etc/xdg/xdg-terminals.list
test -f /usr/share/applications/com.mitchellh.ghostty.desktop
test -f /usr/share/applications/com.onitsoga.OniBlue.PdfViewer.desktop
/usr/libexec/oni-blue/pdf-viewer --check
# Installs and updates from ArtCraft's OCI source need a session bus of their own
command -v dbus-run-session >/dev/null; systemctl -q is-enabled dbus-broker.service
grep -q "dbus-run-session" /usr/lib/systemd/system/oni-flatpak-update.service
test -f /usr/share/wayland-sessions/hyprland-uwsm.desktop   # the ONI BLUE session (greeter memory, tmpfiles oni-blue-greeter.conf)
# First boot and login: no wait for the whole boot, start-up screen, splash backdrop
grep -q '^Exec=systemd-cat -t uwsm uwsm start -g -1 ' /usr/share/wayland-sessions/hyprland-uwsm.desktop
test -L /etc/systemd/user/graphical-session.target.wants/oni-startup-screen.service
test -s /usr/share/oni-blue/startup/shell.qml; test -s /usr/share/oni-blue/mark/OniMark.qml
# Our apps and helper text speak the person's language (docs/MAINTAINING.md → Translations → Our apps)
chmod 0755 /usr/share/oni-blue/i18n/oni_i18n.py
test -s /usr/share/oni-blue/i18n/OniI18n.qml
test -x /usr/share/oni-blue/i18n/oni-tr
for a in startup wallpapers-app browser-picker security-app ai-tools-app packages-app tasks-app; do
    test -f "/usr/share/oni-blue/$a/OniI18n.qml"
    test -s "/usr/share/oni-blue/$a/translations/de.json"
done
[ "$(HOME=/nonexistent LANG=de_DE.UTF-8 /usr/share/oni-blue/i18n/oni-tr 'Not now')" = "Nicht jetzt" ]
for u in oni-boot-backdrop oni-splash-finish oni-preload; do systemctl -q is-enabled "$u.service"; done
test "$(wc -l < /usr/share/oni-blue/preload.list)" -gt 500
python3 -c 'import gi; gi.require_version("GdkPixbuf", "2.0"); from gi.repository import GdkPixbuf'   # boot-backdrop
grep -q 'SetBootProgressFunction' /usr/share/plymouth/themes/oni-blue/oni-blue.script   # real-time splash
grep -q '^NAME="ONI BLUE DX"' /usr/lib/os-release
grep -q '^ID=oni-blue$' /usr/lib/os-release; grep -q '^ID_LIKE="fedora"$' /usr/lib/os-release
grep -q '^LOGO=oni-blue-logo$' /usr/lib/os-release
grep -q "^VERSION=\"$FEDORA_VER\"$" /usr/lib/os-release; ( ! grep -q '^OSTREE_VERSION=' /usr/lib/os-release )
test -s /usr/share/icons/hicolor/scalable/apps/oni-blue-logo.svg
grep -q "^release = \"$FEDORA_VER\"$" /etc/containers/toolbox.conf
# Wallpapers: the DMS defaults exist, and each mode has its folder
test -s /usr/share/backgrounds/oni-blue/dark/oni-blue-procession-dark.png
test -s /usr/share/backgrounds/oni-blue/light/oni-blue-procession-light.png
for p in $(jq -r '.wallpaperPath, .wallpaperPathDark, .wallpaperPathLight' /etc/skel/.local/state/dms/session.json); do test -s "$p"; done
test -s /usr/share/icons/hicolor/scalable/apps/oni-blue.svg
test -s /usr/share/icons/hicolor/256x256/apps/fedora-logo-icon.png
# Welcome guide: its own window (WebKitGTK), so it opens before any browser is installed
test -s /usr/share/oni-blue/guide/index.html; test -f /usr/share/applications/com.onitsoga.OniBlue.Welcome.desktop
test ! -e /usr/share/applications/oni-blue-welcome.desktop
/usr/libexec/oni-blue/welcome --check
( ! grep -q xdg-open /usr/share/applications/com.onitsoga.OniBlue.Welcome.desktop )
# It opens by itself once, at a new account's first login: the marker comes only from
# /etc/skel (never for accounts made before an update), and never on the live USB
test -s /etc/skel/.local/state/oni-blue/welcome-guide-pending
test -L /etc/systemd/user/graphical-session.target.wants/oni-welcome-guide.service
grep -q '^ConditionPathExists=%h/.local/state/oni-blue/welcome-guide-pending$' /usr/lib/systemd/user/oni-welcome-guide.service
grep -q '^ConditionPathExists=!/usr/libexec/oni-blue/oni-install$' /usr/lib/systemd/user/oni-welcome-guide.service
# GTK 3 apps follow light and dark (ONI-167): a new account's first login runs DMS's
# own GTK apply script, unchanged, once. The script must still be where DMS keeps it,
# with the same apply/patch steps (if DMS moves it, the step does nothing: fix it)
test -s /etc/skel/.local/state/oni-blue/gtk-apply-pending
test -L /etc/systemd/user/graphical-session.target.wants/oni-gtk-first-apply.service
grep -q '^ConditionPathExists=%h/.local/state/oni-blue/gtk-apply-pending$' /usr/lib/systemd/user/oni-gtk-first-apply.service
grep -q '^ConditionPathExists=!/usr/libexec/oni-blue/oni-install$' /usr/lib/systemd/user/oni-gtk-first-apply.service
test -x /usr/libexec/oni-blue/gtk-first-apply; bash -n /usr/libexec/oni-blue/gtk-first-apply
test -f "$DMS_QML"/scripts/gtk.sh
grep -q 'apply)' "$DMS_QML"/scripts/gtk.sh; grep -q 'patch)' "$DMS_QML"/scripts/gtk.sh
test -d /usr/share/themes/adw-gtk3; test -d /usr/share/themes/adw-gtk3-dark
# The dock's launcher (left end of the dock) shows the full mark; its file must exist
test -s "$(jq -r '.dockConfigs[0].launcherLogoCustomPath' /etc/skel/.config/dms/settings.json)"
# Oni Blue's launcher (oniLauncher, card ONI-128): its dock button replaces DMS's for new
# accounts (DMS's own launcherEnabled switch), the keys and the gesture open it through
# oni-launcher, and web search starts off (privacy)
for f in plugin.json LauncherDaemon.qml LauncherWidget.qml LauncherSettings.qml DmsBridge.qml LauncherModel.qml LauncherPanel.qml LauncherWindow.qml Model.js Calc.js; do
    test -f "/etc/xdg/quickshell/dms-plugins/oniLauncher/$f"
done
jq -e '.dockConfigs[0].launcherEnabled == false and any(.dockConfigs[0].widgets[]; .widgetId == "oniLauncher" and .enabled == true)' /etc/skel/.config/dms/settings.json >/dev/null
jq -e '.oniLauncher.enabled == true and .oniLauncher.webOn == false' /etc/skel/.config/dms/plugin_settings.json >/dev/null
test -x /usr/bin/oni-launcher; bash -n /usr/bin/oni-launcher
# Super alone opens nothing (owner, 2026-12-03): Super+Space is the launcher
( ! grep -q 'Super_L' /etc/skel/.config/hypr/dms/binds.lua )
for k in '"SUPER + SPACE", hl.dsp.exec_cmd("oni-launcher toggle")' '"SUPER + R", hl.dsp.exec_cmd("oni-launcher run")'; do
    grep -qF "$k" /etc/skel/.config/hypr/dms/binds.lua || { echo "FAIL: launcher key not seeded: $k" >&2; exit 1; }
done
( ! grep -q 'spotlight' /etc/skel/.config/hypr/dms/binds.lua )
grep -q 'launcher *= run("oni-launcher open")' /usr/share/oni-blue/hypr/gestures.lua
# Dock look (owner, 2026-11-29): primary-colored 2 px border, no magnification
jq -e '.dockConfigs[0] | .borderEnabled == true and .borderColor == "primary" and .borderThickness == 2 and .magnification == false' /etc/skel/.config/dms/settings.json >/dev/null
# Weather: nothing automatic and no default city. The installer asks (location, a city
# or none) and writes the answer into the new account.
jq -e '(.useAutoLocation // false) == false' /etc/skel/.config/dms/settings.json >/dev/null
jq -e '.weatherLocation == "" and .weatherCoordinates == ""' /etc/skel/.local/state/dms/session.json >/dev/null
# The login screen asks for no weather: it reads these files, and its fetch can start before
# session.json loads, with DMS's default city (New York). Weather off on the lock screen (the
# login screen follows it), in both keys DMS keeps in step; the installer turns it back on for
# an account that picked a place. The lock widgets are DMS's defaults (docs/MAINTAINING.md -> Login screen).
S=/etc/skel/.config/dms/settings.json
jq -e '.lockScreenShowWeather == false and ([.lockScreenWidgetInstances[] | select(.widgetType == "lockStatus") | .config.showWeather] == [false])' $S >/dev/null
grep -q '^    lockScreenShowWeather: {' "$DMS_QML"/DCommon/Common/settings/SharedSettingsSpec.js
for id in $(jq -r '.lockScreenWidgetInstances[] | "\(.id)/\(.widgetType)"' $S); do
  grep -q "entry(\"${id%/*}\", \"${id#*/}\"" "$DMS_QML"/DCommon/Common/settings/SharedSettingsSpec.js
done
[ "$(jq '.lockScreenWidgetInstances | length' $S)" = "$(grep -c 'entry("lock_' "$DMS_QML"/DCommon/Common/settings/SharedSettingsSpec.js)" ]
# Fedora's logo files now hold our mark (the SVG title says so)
grep -q '<title>ONI BLUE' /usr/share/fedora-logos/fedora_logo.svg
grep -q '<title>ONI BLUE' /usr/share/icons/hicolor/scalable/places/start-here.svg
LSI="$(lsinitrd "/usr/lib/modules/$KVER/initramfs.img")"
for f in oni-blue.script center.png comets.png ring-23.png tick-3-on.png wordmark.png; do
    grep "plymouth/themes/oni-blue/$f" <<<"$LSI" >/dev/null
done
# TPM + PIN unlock at start-up (ONI-117): systemd-cryptsetup and the TPM library it loads
grep -q 'usr/bin/systemd-cryptsetup$' <<<"$LSI"; grep -q 'libtss2-esys' <<<"$LSI"
grep -q '^Theme=oni-blue' /etc/plymouth/plymouthd.conf
grep -q 'rhgb' /usr/lib/bootc/kargs.d/10-oni-blue-splash.toml
rpm -q power-profiles-daemon; ( ! rpm -q tuned )
test -f /etc/xdg/menus/hyprland-applications.menu
test -L /etc/systemd/user/graphical-session.target.wants/dms.service
test -d /usr/share/icons/Bibata-Modern-Classic
# Bibata is the system cursor default (DMS's "System Default" reads this key)
glib-compile-schemas /usr/share/glib-2.0/schemas 2>&1 | grep -v "are deprecated" || true
[ "$(gsettings get org.gnome.desktop.interface cursor-theme 2>/dev/null)" = "'Bibata-Modern-Classic'" ] \
  || { echo "FAIL: cursor-theme default is not Bibata" >&2; exit 1; }
# Papirus icons: GTK's default, and DMS's per-mode pair in skel (each theme must exist)
[ "$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null)" = "'Papirus-Dark'" ] \
  || { echo "FAIL: icon-theme default is not Papirus-Dark" >&2; exit 1; }
for t in Papirus Papirus-Dark Papirus-Light; do test -s "/usr/share/icons/$t/icon-theme.cache"; done
for t in $(jq -r '.iconThemeDark, .iconThemeLight' /etc/skel/.config/dms/settings.json); do test -f "/usr/share/icons/$t/index.theme"; done
test -s /usr/share/licenses/papirus-icon-theme/LICENSE
[ "$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null)" = "'adw-gtk3-dark'" ] \
  || { echo "FAIL: gtk-theme default is not adw-gtk3-dark" >&2; exit 1; }
# GNOME Web is a Flatpak, so it can be uninstalled (owner, 2026-12-03); nothing
# privacy-related on by default: its own settings file in skel turns suggestions off
( ! rpm -q epiphany >/dev/null )
grep -qx org.gnome.Epiphany /usr/share/oni-blue/flatpaks.list
grep -qx 'use-search-suggestions=false' /etc/skel/.var/app/org.gnome.Epiphany/config/glib-2.0/settings/keyfile
test -d /usr/share/themes/adw-gtk3-dark/gtk-3.0
test -s /usr/share/oni-blue/ghostty/shaders/cursor_tail.glsl
test -s /usr/share/oni-blue/starship.toml
test -x /usr/libexec/oni-blue/browser-picker; test -s /usr/share/oni-blue/browser-picker/shell.qml
python3 -c "import ast; ast.parse(open('/usr/libexec/oni-blue/browser-picker').read())"
# Site icons are read from the browsers' own databases with Python's sqlite3
python3 -c 'import sqlite3, fcntl'
grep -q -- '--refresh-icons' /usr/share/oni-blue/browser-picker/shell.qml
grep -q 'fonts/phosphor/Phosphor-Duotone.ttf' /usr/share/oni-blue/browser-picker/shell.qml   # duotone buttons
# The picker keeps the default browser unless the person turns it off (owner, 2026-11-30)
grep -q "'keep_default': True" /usr/libexec/oni-blue/browser-picker
grep -q 'opt("keep_default", true)' /usr/share/oni-blue/browser-picker/shell.qml
# The picker's Copy button puts the link on the clipboard with wl-copy
command -v wl-copy >/dev/null
# The picker closes only from inside (owner, 2026-12-07): a cleared focus grab takes the
# grab back, never closes it; one picker at a time; its log goes to the journal
grep -q 'onCleared: Qt.callLater(() => win.keyboardLost(' /usr/share/oni-blue/browser-picker/shell.qml
( ! grep -nE 'onCleared:.*close' /usr/share/oni-blue/browser-picker/shell.qml )
grep -q 'lock_picker(None if url else 1)' /usr/libexec/oni-blue/browser-picker
command -v systemd-cat >/dev/null
# Open and save dialogs: Dux Files' portal must exist for our portals.conf to name it
grep -q 'org.freedesktop.impl.portal.FileChooser=dfiles' /etc/xdg/xdg-desktop-portal/hyprland-portals.conf
grep -q 'Interfaces=.*org.freedesktop.impl.portal.FileChooser' /usr/share/xdg-desktop-portal/portals/dfiles.portal
grep -q '^default=hyprland;gtk' /usr/share/xdg-desktop-portal/hyprland-portals.conf \
    || { echo "FAIL: Hyprland's own portals.conf changed; check /etc/xdg/xdg-desktop-portal/hyprland-portals.conf still matches it" >&2; exit 1; }
desktop-file-validate /usr/share/applications/oni-browser-picker.desktop
test -s /usr/share/icons/hicolor/scalable/apps/oni-browser-picker.svg
test -s /usr/share/icons/hicolor/scalable/apps/oni-your-style.svg
# Fingerprint and security keys: DMS's probe looks for both PAM modules; oni-auth adds them
test -f /usr/lib64/security/pam_fprintd.so; test -f /usr/lib64/security/pam_u2f.so
command -v fprintd-enroll pamu2fcfg >/dev/null
grep -q '^-auth .*pam_u2f.so' /etc/pam.d/sudo; ( ! grep -v '^#' /etc/pam.d/sudo | grep nouserok >/dev/null )   # sudo: key or finger, never a free pass
test -x /usr/libexec/oni-blue/oni-auth; /usr/libexec/oni-blue/oni-auth selftest
# Mail and Maps in DMS Default apps (ONI-155): web mail and OpenStreetMap entries
chmod 0755 /usr/libexec/oni-blue/web-handler
desktop-file-validate /usr/share/applications/oni-webmail-gmail.desktop /usr/share/applications/oni-webmail-outlook.desktop /usr/share/applications/oni-webmaps-osm.desktop /usr/share/applications/oni-web-ask.desktop
# No site picked for you (privacy rule): until DMS Default apps sets one, a click asks
grep -qx 'x-scheme-handler/mailto=oni-web-ask.desktop' /usr/share/applications/hyprland-mimeapps.list
grep -qx 'x-scheme-handler/geo=oni-web-ask.desktop' /usr/share/applications/hyprland-mimeapps.list
test "$(/usr/libexec/oni-blue/web-handler --print osm geo:1,2)" = 'https://www.openstreetmap.org/?mlat=1&mlon=2#map=15/1/2'
# App links (claude-cli://, zed://): xdg-open opens the app, or says that none does. The edit
# and its check: docs/MAINTAINING.md -> App links
grep -qx 'x-scheme-handler/claude-cli=claude-code-url-handler.desktop' /usr/share/applications/hyprland-mimeapps.list
bash /ctx/xdg-open.sh
bash /ctx/check-links.sh
# Apps' automatic gain can't change the microphone's level: docs/MAINTAINING.md -> Microphone level
bash /ctx/check-mic-level.sh
# No password manager in the image (owner, 2026-12-02): people pick their own. Security →
# Saved passwords installs Bitwarden or KeePassXC from Flathub, 1Password with ujust
( ! rpm -q keepassxc >/dev/null ); ( ! rpm -q 1password >/dev/null ); ( ! rpm -q bitwarden >/dev/null )
grep -q '^install-1password ' /usr/share/oni-blue/just/oni-blue.just
# Bitwarden's Flatpak unlocks with the system password through its own polkit action
xmllint --noout /usr/share/polkit-1/actions/com.bitwarden.Bitwarden.policy
grep -q '<action id="com.bitwarden.Bitwarden.unlock">' /usr/share/polkit-1/actions/com.bitwarden.Bitwarden.policy
grep -q '^install-proton-pass-cli ' /usr/share/oni-blue/just/oni-blue.just
# Proton Pass: its app and pass-cli through ai-tools (hidden from the AI Tools window and list)
grep -q '^install-proton-pass ' /usr/share/oni-blue/just/oni-blue.just
/usr/libexec/oni-blue/ai-tools list | grep '^proton-pass ' >/dev/null
/usr/libexec/oni-blue/ai-tools list | grep '^pass-cli ' >/dev/null
( ! HOME=/tmp/aitools /usr/libexec/oni-blue/ai-tools list --json | jq -e 'any(.[]; .id == "pass-cli")' >/dev/null )
# Saved passwords: passwd re-keys the keyring, the helper answers without a session (no
# keyring service: "none"), gcr's socket asks it for SSH_AUTH_SOCK, the login check is on
grep -B1 '^password[[:space:]]*substack[[:space:]]*postlogin' /etc/pam.d/passwd | grep '^-password[[:space:]]*optional[[:space:]]*pam_oo7.so$' >/dev/null
test -x /usr/libexec/oni-blue/passwords; test -u /usr/sbin/unix_chkpwd
( t=$(mktemp -d); HOME=$t XDG_RUNTIME_DIR=$t DBUS_SESSION_BUS_ADDRESS=unix:path=$t/none USER=nobody \
    timeout 60 /usr/libexec/oni-blue/passwords status | jq -e '.login == "none" and .ssh == "keyring" and (.managers | length) == 5 and .clis.pass and .clis.gopass and .clis.lpass and .clis.rbw and (.clis.bw | not)
      and .sshState["1password"] == "off" and .sshState.bitwarden == "off" and (.sshReady.keyring | not)
      and ([.managers[] | select(.id == "1password") | .desktop][0] == "com.onepassword.OnePassword.desktop")'; rm -rf "$t" )
# Bazaar hides what the Security and AI Tools apps install better: it reads the list
# through host-etc, which the override linked into /var/lib/flatpak/overrides gives it
for a in com.onepassword.OnePassword me.proton.Pass ai.opencode.opencode ai.lmstudio.lm-studio; do grep -qx "$a" /etc/bazaar/blocklist.txt; done
( ! grep -qx com.bitwarden.desktop /etc/bazaar/blocklist.txt )    # the same Flatpak the Security app installs
# Its Curated tab (work and 3D printing apps): valid, at least one section, nothing it hides
python3 - <<'EOF'
import yaml
ids = [a for r in yaml.safe_load(open('/etc/bazaar/config.yaml'))['rows'] for a in r['section']['appids']['list']]
hidden = {l.strip() for l in open('/etc/bazaar/blocklist.txt') if l.strip() and not l.startswith('#')}
assert ids and not hidden & set(ids), hidden & set(ids)
EOF
grep -qx 'filesystems=host-etc:ro;' /usr/share/oni-blue/flatpak-overrides/io.github.kolunmi.Bazaar
grep -qx 'L /var/lib/flatpak/overrides/io.github.kolunmi.Bazaar - - - - /usr/share/oni-blue/flatpak-overrides/io.github.kolunmi.Bazaar' /usr/lib/tmpfiles.d/oni-bazaar.conf
grep -qx io.github.kolunmi.Bazaar /usr/share/oni-blue/flatpaks.list
grep -qx 'ExecStartPost=-/usr/libexec/oni-blue/passwords ssh-env' /usr/lib/systemd/user/gcr-ssh-agent.socket.d/10-oni-blue.conf
test -L /etc/systemd/user/default.target.wants/oni-electron-keyring.service
test -L /etc/systemd/user/default.target.wants/oni-electron-keyring.path
( h=$(mktemp -d); HOME=$h /usr/libexec/oni-blue/electron-keyring; HOME=$h /usr/libexec/oni-blue/electron-keyring --list >/dev/null; rm -rf "$h" )
test -L /etc/systemd/user/graphical-session.target.wants/oni-passwords-check.service
# Auto-login's keyring: its PAM modules are here, and without auto-login it does nothing
test -f /usr/lib64/security/pam_systemd_loadkey.so; test -f /usr/lib64/security/pam_oo7.so
grep -q '^session  *optional  *pam_oo7.so$' /usr/lib/pam.d/oni-keyring-open
systemctl -q is-enabled oni-autologin-keyring.service
timeout 10 /usr/libexec/oni-blue/autologin-keyring
test -L /etc/systemd/user/graphical-session.target.wants/oni-1password-lock.service
bash -n /usr/libexec/oni-blue/lock-1password
STARSHIP_CONFIG=/usr/share/oni-blue/starship.toml starship print-config >/dev/null
# Title-bar plugin must be built for this exact Hyprland, or it won't load
test "$(cat /usr/lib64/hyprland/plugins/hyprbars.built-for)" = "$(rpm -q --qf '%{VERSION}' hyprland)"
# Touchscreen gestures (hyprgrass, built in the same stage, so for the same Hyprland)
test -f /usr/lib64/hyprland/plugins/libhyprgrass.so; test -f /usr/share/licenses/hyprgrass/LICENSE.wf-touch
grep -q 'libhyprgrass.so' /usr/share/oni-blue/hypr/gestures.lua

# Build logs stay out of the shipped image (they hold nothing personal,
# but a clean /var keeps every install identical)
rm -f /var/log/dnf5.log* /var/lib/dnf/system-repo.lock

# The first-login app picker (oni-extras) was removed; make sure it can't come back
test ! -e /usr/bin/oni-extras
test ! -e /usr/lib/systemd/user/oni-welcome.service   # (the app picker's; the guide's is oni-welcome-guide)
# Notification buttons and helpers start apps with launch, so the app outlives the job
test -x /usr/libexec/oni-blue/launch
( ! grep -rn --exclude=launch 'setsid -f' /usr/libexec/oni-blue )
# ...and launch only in safe mode, which has no uwsm or user services: the app stays in
# the login session with that session's settings folders (docs/MAINTAINING.md -> Low memory)
[ "$(grep -c 'setsid -f' /usr/libexec/oni-blue/launch)" = 1 ]
grep -qxF 'if [ -n "${ONI_SAFE_MODE:-}" ]; then exec setsid -f "$@"; fi' /usr/libexec/oni-blue/launch
# DMS stays exactly as packaged: we change what it reads (os-release, icons), not DMS
test -z "$(rpm -V dms dms-cli dux-qt-runtime | grep -v ' /etc/')"   # the shell is inside /usr/bin/dms (dms-cli)
# RAM saver uses these DMS keys: a DMS update that renames one must fail here, not later
for k in frameEnabled frameBlurEnabled blurEnabled hyprlandWindowOpacity; do
    grep -q "^    $k: {" "$DMS_QML"/Common/settings/SettingsSpec.js
done
/usr/libexec/oni-blue/ram-saver recommend >/dev/null
# Software updates: check on startup and notify, on by default (owner, 2026-12-05). DMS
# checks at startup only while it polls, and it polls for the bar widget or updaterNotify
for k in updaterCheckOnStart updaterNotify; do
    grep -q "^    $k: {" "$DMS_QML"/Common/settings/SettingsSpec.js
    jq -e --arg k "$k" '.[$k] == true' /etc/skel/.config/dms/settings.json >/dev/null
done
grep -q 'pollWanted: refCount > 0 || SettingsData.updaterNotify' "$DMS_QML"/Services/SystemUpdateService.qml
# What's new after an update: the notes are in the image (scripts/release-notes.sh, run by
# scripts/build.sh and CI before the build), shown by our DMS plugin
jq -e '.notes | length > 0 and all(.[]; .id and .date and .text)' /usr/share/oni-blue/release-notes.json >/dev/null
# grouped by build, newest first, each with a version and notes, 30 groups at most
jq -e '.builds | length > 0 and length <= 30 and all(.[]; (.version | test("^[0-9]+[.][0-9]{8}")) and (.notes | length) > 0)' \
    /usr/share/oni-blue/release-notes.json >/dev/null
test -f /etc/xdg/quickshell/dms-plugins/oniWhatsNew/plugin.json
jq -e '.oniWhatsNew.enabled == true' /etc/skel/.config/dms/plugin_settings.json >/dev/null
test -L /etc/systemd/user/graphical-session.target.wants/oni-whats-new.service
test -L /etc/systemd/user/graphical-session.target.wants/oni-update-ready.service
test -L /etc/systemd/user/graphical-session.target.wants/oni-update-ready.path
# Its Restart… button opens DMS's power menu over IPC
grep -q 'target: "powermenu"' "$DMS_QML"/DMSShellIPC.qml
test -x /usr/libexec/oni-blue/whats-new
HOME="$(mktemp -d)" /usr/libexec/oni-blue/whats-new print | grep . >/dev/null
grep -q 'oni-blue/whats-new show' /usr/share/applications/com.onitsoga.OniBlue.WhatsNew.desktop
# Graphics: which image fits this PC's cards (standard, nvidia, nvidia-legacy) and the
# switch, for ujust graphics, the installer and the login notice. mokutil reads Secure
# Boot and queues NVIDIA's key. docs/MAINTAINING.md -> Graphics (NVIDIA images)
test -x /usr/libexec/oni-blue/graphics
python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' /usr/libexec/oni-blue/graphics
/usr/libexec/oni-blue/graphics recommend | grep -xE 'standard|nvidia|nvidia-legacy' >/dev/null
/usr/libexec/oni-blue/graphics --json | jq -e '(.cards | type) == "array" and (.recommend | type) == "string"' >/dev/null
test -L /etc/systemd/user/graphical-session.target.wants/oni-graphics-check.service
grep -q '^graphics which=' /usr/share/oni-blue/just/oni-blue.just
command -v mokutil >/dev/null
# Toolbox and distrobox apps: copies in ~/.local/share/applications (container-apps)
test -L /etc/systemd/user/timers.target.wants/oni-container-apps.timer
test -L /etc/systemd/user/default.target.wants/oni-container-apps.path
test -L /etc/systemd/user/graphical-session.target.wants/oni-apps-rescan.path
test -L /etc/systemd/user/graphical-session.target.wants/oni-apps-rescan.service
test -x /usr/libexec/oni-blue/dock-pins; python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' /usr/libexec/oni-blue/dock-pins
test -x /usr/libexec/oni-blue/container-apps
python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' /usr/libexec/oni-blue/container-apps
# Toolbox app (docs/MAINTAINING.md -> Toolbox app); toolbox create must still take -y
test -x /usr/libexec/oni-blue/toolbox-open; bash -n /usr/libexec/oni-blue/toolbox-open
grep -q 'toolbox-open --choose' /usr/share/applications/com.onitsoga.OniBlue.Toolbox.desktop
grep -aq 'assumeyes' /usr/bin/toolbox
# Homebrew and root (docs/MAINTAINING.md): /usr/bin/brew must come before Homebrew's own
# bin in every PATH, which holds while ublue's hooks append Homebrew after the system folders
test -x /usr/bin/brew; bash -n /usr/bin/brew; test -x /usr/libexec/oni-blue/brew-guard
python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' /usr/libexec/oni-blue/brew-guard
grep -q 'export PATH="${PATH}:${HOMEBREW_PREFIX}/bin' /etc/profile.d/brew.sh
grep -q 'fish_add_path --move --append' /usr/share/fish/vendor_conf.d/ublue-brew.fish
grep -q '^install-tailscale ' /usr/share/oni-blue/just/oni-blue.just   # what brew-guard offers for tailscale
# dnf on ONI BLUE (docs/MAINTAINING.md): /usr/bin/dnf and yum go through the front door, so
# an install works at once and stays after a restart. dnf5 itself stays Fedora's.
[ "$(readlink /usr/bin/dnf)" = dnf5 ]; [ "$(readlink /usr/bin/yum)" = dnf5 ]   # what we replace
ln -sf /usr/libexec/oni-blue/dnf /usr/bin/dnf
ln -sf /usr/libexec/oni-blue/dnf /usr/bin/yum
systemctl enable oni-packages-boot.service       # only runs when a restart came before keeping
systemctl --global enable oni-packages-notify.path oni-packages-notify.service
bash -n /usr/libexec/oni-blue/dnf
for f in dnf-door oni-packages; do python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' /usr/libexec/oni-blue/$f; done
grep -q 'exec.path">/usr/libexec/oni-blue/dnf-door<' /usr/share/polkit-1/actions/com.onitsoga.oniblue.packages.policy
# System Packages: the window that lists them (Quickshell, runs only while open)
test -x /usr/libexec/oni-blue/packages-app; bash -n /usr/libexec/oni-blue/packages-app
test -s /usr/share/oni-blue/packages-app/shell.qml
grep -qx 'Exec=/usr/libexec/oni-blue/packages-app' /usr/share/applications/com.onitsoga.OniBlue.Packages.desktop
desktop-file-validate /usr/share/applications/com.onitsoga.OniBlue.Packages.desktop
grep -qx 'distribution = fedora' /usr/share/dnf/plugins/copr.vendor.conf   # dnf copr enable: fedora-45, not oni-blue-45
/usr/bin/dnf --version >/dev/null   # a container: straight to dnf5
# ujust waits for dnf's keep step (or an update) instead of failing "Transaction in progress"
test -x /usr/libexec/oni-blue/rpm-ostree-idle; bash -n /usr/libexec/oni-blue/rpm-ostree-idle; command -v jq >/dev/null
grep -q 'PathChanged=/var/lib/oni-blue/packages$' /usr/lib/systemd/user/oni-packages-notify.path   # the folder: see the unit
# DMS runs the shell it carries (unpacked into /run/user, see dms.service.d/10-oni-blue.conf):
# nothing points it at another folder. No DMS_SHELL_DIR in its drop-ins or anywhere the
# user manager or a login takes its environment from, no -c/--config, no ExecStart of ours
( ! grep -rqsE '^[^#]*DMS_SHELL_DIR' /usr/lib/systemd/user/dms.service.d /usr/lib/systemd/user.conf.d /etc/systemd /usr/lib/environment.d /etc/environment.d /etc/environment /etc/profile.d /usr/share/oni-blue/hypr /etc/xdg/uwsm /usr/libexec/oni-blue )
( ! grep -rqsE '^[^#]*\bdms\b.*[[:space:]](-c|--config)([[:space:]=]|$)' /usr/share/oni-blue/hypr /usr/libexec/oni-blue /usr/lib/systemd/user /etc/xdg/uwsm /etc/skel/.config/hypr )
( ! grep -rq '^ExecStart=' /usr/lib/systemd/user/dms.service.d )   # ExecStartPre (waits) is fine
# If /usr/share/quickshell/dms comes back (a dms package with its shell on disk again), this
# fails: the owner approved DMS_SHELL_DIR for that one path (53 MB less memory per user,
# .claude/rules/dms.md, docs/MAINTAINING.md -> Idle memory). Any other path: ask the owner
test ! -e /usr/share/quickshell/dms
# Title bars: Auto by default; our picks (Ghostty a bar; Wallpapers and Security none, they
# draw their own, checked above) are a system default the user's hyprbars-user.txt overrides (ONI-163)
grep -qP '^com\\\.mitchellh\\\.ghostty\tbar$' /usr/share/oni-blue/hypr/hyprbars-defaults.txt
grep -q 'hyprbars-defaults.txt' /usr/share/oni-blue/hypr/general.lua
( ! grep -qvP '^#' /etc/skel/.config/hypr/hyprbars-user.txt )
test -x /usr/bin/hyprbars-toggle; bash -n /usr/bin/hyprbars-toggle
( ! grep -qi zenity /usr/bin/hyprbars-toggle )   # title bars are set in DMS → Title bars only (owner, 2026-11-30)
desktop-file-validate /usr/share/applications/com.onitsoga.OniBlue.TitleBars.desktop
# Emoji picker reads its list on the first search (DMS doesn't refresh on late loads)
grep -q 'ensureLoaded()' /etc/xdg/quickshell/dms-plugins/oniEmoji/OniEmoji.qml
test -s /usr/share/unicode/cldr/common/annotations/en.xml   # emoji keywords (cldr-emoji-annotation)
# Last, once nothing installs or removes a package any more: the image's own packages, which
# dnf may not remove (dnf-door, docs/MAINTAINING.md -> dnf on ONI BLUE)
/usr/libexec/oni-blue/base-packages
grep -qx bash /etc/dnf/protected.d/oni-blue.conf
# What's new: every package's version and Fedora's security fixes in this image, for
# comparing two versions on a PC (oni_updates.py, docs/RELEASES.md -> Release notes).
# Fedora's advisories need its update metadata: without it the file still lists packages.
python3 -I /usr/share/oni-blue/updates/oni_updates.py write
python3 -I -c 'import json, sys; d = json.load(open("/usr/share/oni-blue/packages.json")); p = d["packages"]; sys.exit(0 if all(p.get(n) for n in ("kernel", "dms", "hyprland", "mesa")) and isinstance(d["security"], (list, type(None))) else "packages.json: packages missing")'
