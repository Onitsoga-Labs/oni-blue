#!/usr/bin/env bash
set -euo pipefail

# Every download tries again on a passing server error (2026-11-30: a GitHub HTTP 618
# stopped a build that worked a minute later). Checksums below still check each file.
curl() { command curl --retry 4 --retry-all-errors --retry-delay 5 --connect-timeout 20 "$@"; }

COPRS=(
  nett00n/hyprland   # Hyprland, uwsm, hyprland-plugins (not in official Fedora repos)
  duxlabs/dms        # Dux Modular Shell (DMS)
  duxlabs/dux-repo   # Quickshell >= 0.3, Ghostty, Dux Files, matugen
)

# --- Repos -------------------------------------------------------------
for c in "${COPRS[@]}"; do dnf5 -y copr enable "$c"; done

# --- Packages ----------------------------------------------------------
mapfile -t PKGS < <(grep -vE '^\s*(#|$)' /ctx/packages.txt)
# VM tools for this PC's own architecture (x86 and ARM builds come from one list)
case "$(uname -m)" in
  x86_64)  PKGS+=(qemu-system-x86-core qemu-device-display-virtio-vga-gl edk2-ovmf) ;;
  aarch64) PKGS+=(qemu-system-aarch64-core qemu-device-display-virtio-gpu-gl edk2-aarch64) ;;
esac
# The login screen's users get fixed numbers (/etc/sysusers.d), made before their
# packages would make them with whatever number is free
systemd-sysusers /etc/sysusers.d/dms-greeter.conf /etc/sysusers.d/greetd.conf
dnf5 -y install "${PKGS[@]}"

# --- Login screen: greetd with DMS's greeter; the GNOME desktop goes (owner, 2026-12-01) ---
# GDM was GNOME Shell, so the login screen kept the whole GNOME desktop in the image. A
# broken update is undone by booting the previous version; settings that break the desktop,
# by the login screen's safe mode. docs/MAINTAINING.md -> Login screen.
# This set takes nothing else with it (dnf5 remove --assumeno, 2026-12-01). GNOME Software
# goes here, not with the replaced apps below: it holds gnome-app-list.
dnf5 -y remove gnome-software gdm gnome-shell mutter gnome-session gnome-session-wayland-session gnome-classic-session \
  gnome-control-center nautilus ptyxis gnome-initial-setup yelp malcontent-control gnome-user-share \
  gnome-remote-desktop xdg-desktop-portal-gnome gnome-settings-daemon gnome-online-accounts gvfs-goa \
  localsearch evolution-data-server gnome-browser-connector
# What only those held. rpm -e stops the build if anything still needs one (dnf would
# remove that too). Never libtinysparql (it takes DMS and Dux Files) or malcontent-libs (Flatpak).
mapfile -t ORPH < <(rpm -q --qf '%{NAME}\n' gnome-shell-common mutter-common gnome-control-center-filesystem \
  gnome-online-accounts-libs msgraph gnome-bluetooth gnome-bluetooth-libs gjs mozjs140 tinysparql gnome-autoar \
  desktop-backgrounds-gnome gnome-app-list xorg-x11-xinit malcontent | grep -v ' ')
[ "${#ORPH[@]}" -eq 0 ] || rpm -e "${ORPH[@]}"
# Ours: config.toml (system_files) names the greeter, so dux-greeter's install script left
# it alone; greetd's own copy lands as .rpmnew. Enabled by hand, never `dms-greeter enable`
# (it asks questions and edits more than this).
rm -f /etc/greetd/config.toml.rpmnew /etc/greetd/config.toml.backup-*
systemctl enable greetd.service oni-greeter-keyboard.service
chmod 0755 /usr/libexec/oni-blue/greeter-keyboard /usr/libexec/oni-blue/safe-mode /usr/libexec/oni-blue/safe-mode-note
# PIN login (ONI-192): a socket, no daemon; the start-up step only runs once an account
# has a PIN, and the TPM enrolment once after an install that asked for it
systemctl enable oni-pin.socket oni-pin-boot.service oni-tpm-enroll.service
chmod 0755 /usr/libexec/oni-blue/oni-pin /usr/libexec/oni-blue/tpm
# The greeter's Oni Blue look until someone syncs their own (tmpfiles oni-blue-greeter.conf):
# the colors DMS makes from a new account's wallpaper, made here the same way, as nobody
mkdir -p /usr/share/oni-blue/greeter /tmp/greeter-colors/cfg
chown -R nobody /tmp/greeter-colors
setpriv --reuid=nobody --regid=nobody --clear-groups env HOME=/tmp/greeter-colors \
  dms matugen generate --state-dir /tmp/greeter-colors --config-dir /tmp/greeter-colors/cfg \
  --shell-dir /usr/share/quickshell/dms --kind image --mode dark --run-user-templates=false \
  --value "$(jq -r .wallpaperPathDark /etc/skel/.local/state/dms/session.json)" >/dev/null
install -m 0644 /tmp/greeter-colors/dms-colors.json /usr/share/oni-blue/greeter/colors.json
rm -rf /tmp/greeter-colors
# The login screen lists Oni Blue and its safe mode only: plain Hyprland (no uwsm) is
# hidden, and the uwsm session is called Oni Blue
f=/usr/share/wayland-sessions/hyprland.desktop
grep -q '^NoDisplay=true' "$f" || sed -i '/^\[Desktop Entry\]$/a NoDisplay=true' "$f"
sed -i -e 's/^Name=.*/Name=Oni Blue/' -e '/^Name\[/d' /usr/share/wayland-sessions/hyprland-uwsm.desktop

# --- Cursor not packaged in Fedora (fetched from the upstream release) ---
# (No Nerd Font download: Ghostty has JetBrains Mono and Nerd Font icons built in,
#  and Fedora's jetbrains-mono-fonts covers other apps. Saves 233 MB.)
mkdir -p /usr/share/icons
# Pinned to a release and checked, like the fonts below (Renovate doesn't watch this one)
BIBATA_VER=v2.0.7
curl -fsSL -o /tmp/bibata.tar.xz "https://github.com/ful1e5/Bibata_Cursor/releases/download/$BIBATA_VER/Bibata-Modern-Classic.tar.xz"
echo "7d3495864e5bbef02f5e77de760b2905903b63c71495a78ef6306d19a3b556d8  /tmp/bibata.tar.xz" | sha256sum -c -
tar -xJf /tmp/bibata.tar.xz -C /usr/share/icons && rm -f /tmp/bibata.tar.xz

# --- DMS default fonts not packaged in Fedora (Google Fonts, SIL OFL 1.1) ---
# Pinned to a commit and checked: fonts are parsed by every app and the login screen
GF=https://raw.githubusercontent.com/google/fonts/38f49ace70adb7c6cfa5953562eba3fd59a01cb7/ofl
FD=/usr/share/fonts/oni-blue
FL=/usr/share/licenses/oni-blue-fonts
mkdir -p "$FD" "$FL"
curl -fsSL -o "$FD/GoogleSansFlex.ttf" "$GF/googlesansflex/GoogleSansFlex%5BROND,opsz,slnt,wdth,wght%5D.ttf"
curl -fsSL -o "$FD/DMSerifDisplay-Regular.ttf" "$GF/dmserifdisplay/DMSerifDisplay-Regular.ttf"
curl -fsSL -o "$FD/DMSerifDisplay-Italic.ttf" "$GF/dmserifdisplay/DMSerifDisplay-Italic.ttf"
curl -fsSL -o "$FL/GoogleSansFlex-OFL.txt" "$GF/googlesansflex/OFL.txt"
curl -fsSL -o "$FL/DMSerifDisplay-OFL.txt" "$GF/dmserifdisplay/OFL.txt"
sha256sum -c - <<SUMS
a9ac770798857d5e8ac593ced42b22e40a7c08cec98319f92b0eccc2783a77ba  $FD/GoogleSansFlex.ttf
8cc3643535edf039aa5d95440a8542735e9197e4f4b8d9303e980fefbf5ab616  $FD/DMSerifDisplay-Regular.ttf
df74c0ac387baeaeb0fe4f2324e1668e6a3ed8c09cd9796fe162c71753e19e45  $FD/DMSerifDisplay-Italic.ttf
fc13d69f63e36d284b6e383d4d1463d8ad404f0aa065e57cf961252d51063137  $FL/GoogleSansFlex-OFL.txt
a3e5cdd67d4571dd0a24fcc968de0efde7ae97ef752daf0906e4767619dd7231  $FL/DMSerifDisplay-OFL.txt
SUMS
fc-cache -f "$FD"
# Brand fonts (Outfit, Plus Jakarta Sans; OFL), vendored in system_files: the wordmark's
# faces, for any app that wants them by name.
fc-cache -f /usr/share/fonts/oni-blue-brand

# --- Phosphor icons (MIT, phosphor-icons/web). Thin: the title bar buttons' glyphs
# (hyprbars, build-hyprbars.sh patch 3). Bold: the installer's small ticks. Duotone: the
# installer's icons (it runs on this image) and the browser picker's New window and
# private buttons. Pinned to a tag and checked, so a glyph never moves under us. The
# fonts' license sits next to them.
PH_VER=2.1.2
PH=https://raw.githubusercontent.com/phosphor-icons/web/v$PH_VER
mkdir -p /usr/share/fonts/phosphor
curl -fsSL -o /usr/share/fonts/phosphor/Phosphor-Bold.ttf "$PH/src/bold/Phosphor-Bold.ttf"
echo "10a0a1cb4f8156a420f9f84cf34c4e9871e58ed2ddea1f6a8079ad07243a7fb2  /usr/share/fonts/phosphor/Phosphor-Bold.ttf" | sha256sum -c -
curl -fsSL -o /usr/share/fonts/phosphor/Phosphor-Thin.ttf "$PH/src/thin/Phosphor-Thin.ttf"
echo "f40473506b4ab4fcfd2b5c32fb235f9e22def891e58e01da866e1e18974e79f2  /usr/share/fonts/phosphor/Phosphor-Thin.ttf" | sha256sum -c -
curl -fsSL -o /usr/share/fonts/phosphor/Phosphor-Duotone.ttf "$PH/src/duotone/Phosphor-Duotone.ttf"
echo "80e6f0d6fa8ce96a9933f48aaabddc592c5d2b52caf8f010a7e54a17c74084bf  /usr/share/fonts/phosphor/Phosphor-Duotone.ttf" | sha256sum -c -
curl -fsSL -o /usr/share/fonts/phosphor/LICENSE "$PH/LICENSE"
fc-cache -f /usr/share/fonts/phosphor

# --- Starship prompt (Fedora doesn't package it). Pinned to a release with our own
# checksums (a checksum from the same release can't catch a swapped release).
SS_VER=v1.27.0
case "$(uname -m)" in
    x86_64)  SS_SUM=10c8eb4cb3b761d9bf59ea828444c2dab36c900b7d69a69e08814b286969df89 ;;
    aarch64) SS_SUM=341f5cbf24699fa0b27ec88965ad25f862ea09e15d35a543fd6ffdff1d2aa00d ;;
esac
SS_URL="https://github.com/starship/starship/releases/download/$SS_VER/starship-$(uname -m)-unknown-linux-musl.tar.gz"
SS_DIR="$(mktemp -d)"
curl -fsSL -o "$SS_DIR/s.tar.gz" "$SS_URL"
echo "$SS_SUM  $SS_DIR/s.tar.gz" | sha256sum -c -
tar -xzf "$SS_DIR/s.tar.gz" -C /usr/bin starship
chmod 0755 /usr/bin/starship
rm -rf "$SS_DIR"

# Ghostty cursor trail shader: vendored in system_files/usr/share/oni-blue/ghostty/shaders
# (sahaj-b/ghostty-cursor-shaders, MIT, pinned commit). No download at build time.

# --- Updates only from us: once our signing key ships (scripts/setup-signing.sh puts it
# in system_files/etc/pki/containers/oni-blue.pub), updates from ghcr.io/onitsoga-labs
# must carry our signature. Everything else keeps Fedora's default policy.
if [ -s /etc/pki/containers/oni-blue.pub ]; then
    jq '.transports.docker["ghcr.io/onitsoga-labs/oni-blue-dx"] = [{"type": "sigstoreSigned",
          "keyPath": "/etc/pki/containers/oni-blue.pub", "signedIdentity": {"type": "matchRepository"}}]' \
        /usr/share/containers/policy.json > /etc/containers/policy.json
    printf 'docker:\n  ghcr.io/onitsoga-labs:\n    use-sigstore-attachments: true\n' > /etc/containers/registries.d/oni-blue.yaml
    jq -e '.transports.docker["ghcr.io/onitsoga-labs/oni-blue-dx"][0].type == "sigstoreSigned"' /etc/containers/policy.json >/dev/null
fi

# --- Identity: the system says it is Oni Blue, built on Fedora --------------
# ID=oni-blue with ID_LIKE=fedora, as Bluefin does (ID=bluefin). Anything that
# asks "which OS is this?" (DMS, fastfetch, About pages) now gets Oni Blue and our
# LOGO icon, with nothing patched. Tools that need the family read ID_LIKE
# (bootc-image-builder, install scripts). The few that read ID alone are fixed
# below: toolbox (would fall back to an old Fedora) and grub2-switch-to-blscfg.
OSR=/usr/lib/os-release
FEDORA_VER="$(. $OSR && echo "$VERSION_ID")"
sed -i -e '/^ID=/d;/^ID_LIKE=/d;/^NAME=/d;/^PRETTY_NAME=/d;/^LOGO=/d;/^VARIANT=/d;/^VARIANT_ID=/d;/^DEFAULT_HOSTNAME=/d;/^HOME_URL=/d;/^BUG_REPORT_URL=/d;/^SUPPORT_URL=/d;/^DOCUMENTATION_URL=/d' $OSR
cat >>$OSR <<EOF
ID=oni-blue
ID_LIKE="fedora"
NAME="Oni Blue DX"
PRETTY_NAME="Oni Blue DX (Fedora ${FEDORA_VER})"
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
    printf '%s,Oni Blue,,This is the boot entry for Oni Blue\n' "$loader" | iconv -f UTF-8 -t UTF-16 > "$csv"
    iconv -f UTF-16 -t UTF-8 "$csv" | grep -q ',Oni Blue,,'
done

# --- Low RAM: lighter replacements and fewer always-on services -------------
# power-profiles-daemon does the same job as tuned + tuned-ppd (DMS's power-mode
# toggle uses the same D-Bus API) at a fraction of the memory. Saves ~75 MB.
dnf5 -y swap tuned-ppd power-profiles-daemon
dnf5 -y remove tuned
systemctl enable power-profiles-daemon.service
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
# firewalld stays installed: `ujust firewall use-firewalld` brings it back.
systemctl disable firewalld.service
systemctl enable oni-firewall.service
chmod 0755 /usr/libexec/oni-blue/firewall /usr/lib/NetworkManager/dispatcher.d/50-oni-blue-firewall
# Never `flush ruleset`: it would wipe libvirt's, Podman's, Waydroid's and Tailscale's rules
( ! grep -n '^[^#]*flush ruleset' /usr/share/oni-blue/firewall/oni-blue.nft /usr/libexec/oni-blue/firewall \
    /usr/lib/systemd/system/oni-firewall.service /usr/lib/NetworkManager/dispatcher.d/50-oni-blue-firewall )
# Load the rules in a throwaway network namespace (nft needs one). A broken personal
# file must leave ours in place; a good one is applied (22 opened).
if unshare -rn true 2>/dev/null; then
  mkdir -p /tmp/fw/bad /tmp/fw/good
  echo garbage > /tmp/fw/bad/x.nft
  echo 'add element inet oni_blue open_tcp { 22 }' > /tmp/fw/good/local.nft
  unshare -rn bash -euc '
    nft -c -f /usr/share/oni-blue/firewall/oni-blue.nft
    ( ! ONI_FW_DIR=/tmp/fw/bad /usr/libexec/oni-blue/firewall load 2>/dev/null )
    nft get element inet oni_blue open_tcp "{ 8080 }" >/dev/null
    ONI_FW_DIR=/tmp/fw/good /usr/libexec/oni-blue/firewall load
    nft get element inet oni_blue open_tcp "{ 22 }" >/dev/null'
  rm -rf /tmp/fw
else
  # shortcut: no user namespaces in this builder, so nft can't check; local builds do
  echo "WARN: firewall rules not checked with nft (no network namespace here)" >&2
fi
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
chgrp wheel "$(command -v nethogs)" && chmod 0750 "$(command -v nethogs)"
setcap "cap_net_admin,cap_net_raw,cap_dac_read_search,cap_sys_ptrace+pe" "$(command -v nethogs)"
# 2. CPU power draw: udev rule in /usr/lib/udev/rules.d/90-oni-blue-powercap.rules (admins only)
# 3. fans: sensors are detected on first boot (oni-sensors-detect.service)
systemctl enable oni-sensors-detect.service lm_sensors.service
# One task manager: the DMS system monitor (GNOME System Monitor would be a second one)
dnf5 -y remove gnome-system-monitor

# --- A smaller image: less to copy at install and to download in updates -----
# (Removing only hides a base package; scripts/rechunk.sh, run after the build, is what
# leaves it out of the published image.)
# Leaf packages from the Silverblue base that nothing here needs (~230 MB): the AWS
# SDK (only an optional upload target of the sos report tool), GNOME's help pages and
# GNOME's own wallpapers (DMS points at ours everywhere).
for p in python3-boto3 python3-botocore python3-s3transfer gnome-user-docs gnome-backgrounds; do
  if rpm -q "$p" >/dev/null; then dnf5 -y remove "$p"; fi
done

# --- App launcher cleanup ----------------------------------------------------
# Remove apps we replace: Rygel (TV media sharing, unused network service),
# GNOME Software (Bazaar replaces it), GNOME Tour (not our tour), Firefox RPM (apps must update without
# a restart). Helium is the browser; anyone can add Firefox from Bazaar.
for p in rygel gnome-software firefox firefox-langpacks gnome-tour; do rpm -q "$p" >/dev/null && dnf5 -y remove "$p"; done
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
  [ -n "$osi" ] && [[ "$osi" != *Hyprland* ]] && hide "$f"
done
hide /usr/share/applications/org.gnome.ColorProfileViewer.desktop

# --- Services --------------------------------------------------------------
systemctl enable oni-flatpak-tray.service   # tray icons for Flatpak apps
systemctl enable oni-flatpak-install.service  # desktop apps from Flathub (first boot, then new ones)
systemctl enable oni-vendor-browsers-setup.service oni-vendor-browsers.timer  # Chrome, Edge, Vivaldi from their makers: first boot, then daily
systemctl --global enable oni-vendor-browsers-notice.timer  # a notification when one of them stops getting updates
systemctl --global enable oni-apps-status.service oni-apps-status.path  # a notice while they download
chmod 0755 /usr/libexec/oni-blue/flatpak-install /usr/libexec/oni-blue/apps-status /usr/libexec/oni-blue/pdf-viewer
systemctl --global enable dms.service       # DMS shell for every user (Hyprland session only, see its drop-in)
systemctl --global enable oo7-daemon.service  # the password store; takes the login password from pam_oo7 (its drop-in skips the greeter)
systemctl --global enable oni-ups-check.service    # offer UPS setup when one is plugged in
chmod 0755 /usr/bin/oni-setup-ups /usr/libexec/oni-blue/ups-check
chmod 0755 /usr/bin/oni-android /usr/libexec/oni-blue/android-app
chmod 0755 /usr/bin/oni-launcher
chmod 0755 /usr/libexec/oni-blue/wallpaper-any
systemctl --global enable oni-wallpaper-any.path  # a picture put in Wallpapers/Any shows in dark and light mode
chmod 0755 /usr/libexec/oni-blue/wallpapers
systemctl --global enable oni-wallpaper-next.path  # a wallpaper picked for the other mode (Wallpapers app) is used on the switch
test -f /usr/lib/systemd/user/oni-wallpaper-any.service
systemctl disable waydroid-container.service 2>/dev/null || true   # off until Android is chosen
systemctl enable oni-android-setup.service       # first boot: Android, only if the installer's Android screen asked
systemctl --global enable oni-android-apps.path  # then, in that session: start it, add the app stores (once)
systemctl enable oni-flatpak-update.timer          # Flathub apps update daily on their own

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
systemctl --global enable oni-browser-default.path # links always go through the browser picker (its own setting)

# --- Homebrew and Helium (apps update without a restart) ------------------------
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
systemctl --global enable oni-browser-setup.service  # first login: the browsers picked in the installer (else Helium), links via the picker
systemctl --global enable oni-welcome-guide.service  # a new account's first login: the welcome guide opens, once
systemctl --global enable oni-gtk-first-apply.service  # a new account's first login: DMS's GTK colors on, once (GTK 3 follows light/dark)
systemctl --global enable oni-presets-first-apply.service  # a new account's first login: the installer's Windows/Mac/GNOME pick, once (only with its marker)
systemctl --global enable oni-thorium-update.timer   # daily Thorium update, only once installed (it can't update itself)
systemctl --global enable oni-claude-desktop-update.timer  # daily Claude Desktop update, only once installed

# --- First boot and login: the screen always shows something ---------------------
# uwsm waits up to 65 s for the whole boot (graphical.target) before it starts
# Hyprland. On a first boot, Homebrew's unpacking, the man page index and the
# Flathub apps' wait for the network all hold the boot open, so the login sat on a
# frozen screen for a minute. -g -1: start the desktop as soon as you log in.
f=/usr/share/wayland-sessions/hyprland-uwsm.desktop
sed -i 's|^Exec=uwsm start -e |Exec=uwsm start -g -1 -e |' "$f"
grep -q '^Exec=uwsm start -g -1 -e ' "$f"
systemctl --global enable oni-startup-screen.service  # the moving mark until DMS is up
systemctl enable oni-boot-backdrop.service   # the splash's last frame behind the desktop
systemctl enable oni-splash-finish.service   # the shutdown motion finishes on screen
systemctl enable oni-preload.service         # the desktop read into memory during the login screen
chmod 0755 /usr/libexec/oni-blue/boot-backdrop /usr/libexec/oni-blue/splash-finish
# What the desktop opens first: programs, their libraries, Qt's QML and plugins, DMS,
# fonts and our own screens. installer/build.sh adds the installer.
{
  for b in /usr/bin/Hyprland /usr/bin/quickshell /usr/bin/dms /usr/bin/uwsm /usr/bin/python3; do
    # dms is a static Go program and uwsm a script: ldd fails on them (no libraries to add)
    readlink -f "$b"; { ldd "$b" 2>/dev/null || true; } | awk '$3 ~ /^\// {print $3}' | xargs -r readlink -f
  done
  find /usr/lib64/qt6/qml /usr/lib64/qt6/plugins /usr/share/quickshell/dms /usr/share/uwsm \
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
[ "$(find "$WP/dark" -type f | wc -l)" -eq 7 ] && [ "$(find "$WP/light" -type f | wc -l)" -eq 7 ]

# --- A new account starts on Oni Blue's welcome, not DMS's "What's New" for the
# release we ship. DMS skips it when its own marker (~/.config/dms/.changelog-X.Y)
# exists. Only the new-user template gets it; later DMS releases still show theirs.
DMS_LINE="$(rpm -q --qf '%{VERSION}' dms | grep -oE '^[0-9]+\.[0-9]+')"
# (Not empty: no two files in /etc/skel may be the same, see the check further down)
echo "Oni Blue: new accounts skip DMS $DMS_LINE's What's New" > "/etc/skel/.config/dms/.changelog-$DMS_LINE"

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
  fc-list : family | tr ',' '\n' | tr -d '\\' | grep -qxF "$f" || { echo "FAIL: font $f missing" >&2; exit 1; }
done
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
test -s /usr/share/oni-blue/fastfetch/logo.txt
ff="$(fastfetch --config /etc/xdg/fastfetch/config.jsonc --pipe false -s os 2>&1)"
grep -q "Oni Blue" <<<"$ff" || { echo "fastfetch doesn't show Oni Blue:"; echo "$ff"; exit 1; }
# Login screen (docs/MAINTAINING.md -> Login screen): GNOME's desktop and GDM are gone;
# greetd runs DMS's greeter on Hyprland; the keyring unlocks at login (pam_oo7)
( ! rpm -q gdm gnome-shell mutter gnome-session gnome-control-center nautilus ptyxis gnome-online-accounts >/dev/null )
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
grep -qx 'user = "greeter"' /etc/greetd/config.toml
( ! grep -q initial_session /etc/greetd/config.toml )   # no automatic login in the image
[ "$(ls /etc/greetd)" = config.toml ]
# Fixed numbers for the login screen's users (/etc/sysusers.d)
[ "$(id -u greeter):$(id -g greeter):$(id -u greetd)" = 880:880:881 ]
# Fedora's greetd PAM file opens the keyring; nothing of ours replaces it
grep -q 'pam_oo7.so auto_start' /usr/lib/pam.d/greetd && test ! -e /etc/pam.d/greetd
# The keyboard helper: writes the file once from the installer's layout, puts -C back
# after a `dms-greeter sync`, keeps the rest of the file, and runs twice without change
(
  set -e
  t=$(mktemp -d); mkdir -p "$t/g" "$t/e"
  printf '[default_session]\nuser = "greeter"\ncommand = "/usr/bin/dms-greeter --command hyprland --cache-dir /var/cache/dms-greeter"\n\n[initial_session]\nuser = "oni"\ncommand = "x dms-greeter"\n' > "$t/g/config.toml"
  echo 'KEYMAP=de' > "$t/e/vconsole.conf"
  ONI_GREETD_DIR="$t/g" ONI_ETC_DIR="$t/e" /usr/libexec/oni-blue/greeter-keyboard >/dev/null
  grep -q 'kb_layout = "de"' "$t/g/dms-hypr.lua"
  grep -qx "command = \"/usr/bin/dms-greeter --command hyprland --cache-dir /var/cache/dms-greeter -C $t/g/dms-hypr.lua\"" "$t/g/config.toml"
  grep -qx 'command = "x dms-greeter"' "$t/g/config.toml"
  cp "$t/g/config.toml" "$t/before"; echo 'KEYMAP=fr' > "$t/e/vconsole.conf"
  ONI_GREETD_DIR="$t/g" ONI_ETC_DIR="$t/e" /usr/libexec/oni-blue/greeter-keyboard >/dev/null
  cmp -s "$t/before" "$t/g/config.toml" && grep -q 'kb_layout = "de"' "$t/g/dms-hypr.lua"   # written once, kept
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
command -v keyctl systemd-cryptenroll findmnt lsblk >/dev/null
systemctl -q is-enabled oni-pin.socket oni-pin-boot.service oni-tpm-enroll.service
# The login screen (greetd, xdm_t) may only write a socket labelled xdm_var_run_t: Fedora's
# policy gives /run/greetd*.sock that label. Else its PIN quietly fails (seen in the VM).
grep -qx 'ListenStream=/run/greetd-oni-pin.sock' /usr/lib/systemd/system/oni-pin.socket
matchpathcon -m sock_file /run/greetd-oni-pin.sock | grep -q ':xdm_var_run_t:'
( ! grep -qs '^Wants=.*tpm2.target' /usr/lib/systemd/system/oni-*.service )   # no TPM wait at every start
test ! -e /var/lib/oni-blue/pin   # nobody has a PIN in the image
bash -n /usr/libexec/oni-blue/tpm
test -f /etc/xdg/quickshell/dms-plugins/oniPin/plugin.json
test -f /etc/xdg/quickshell/dms-plugins/oniPin/OniPinSettings.qml
jq -e '.oniPin.enabled == true' /etc/skel/.config/dms/plugin_settings.json >/dev/null
# The greeter's default look: links where DMS looks, to a new account's files and colors
jq -e '.colors.dark.primary | test("^#[0-9a-f]{6}$")' /usr/share/oni-blue/greeter/colors.json >/dev/null
for l in $(awk '$1 == "L" {print $7}' /usr/lib/tmpfiles.d/oni-blue-greeter.conf); do test -s "$l"; done
grep -q '^d /var/cache/dms-greeter ' /usr/lib/tmpfiles.d/dms-greeter.conf   # dux-greeter still makes the folder
# Sessions at the login screen: Oni Blue and its safe mode
grep -q '^NoDisplay=true' /usr/share/wayland-sessions/hyprland.desktop
grep -qx 'Name=Oni Blue' /usr/share/wayland-sessions/hyprland-uwsm.desktop
grep -qx 'Exec=/usr/libexec/oni-blue/safe-mode' /usr/share/wayland-sessions/oni-blue-safe.desktop   # a session file: DesktopNames fails desktop-file-validate
[ "$(LC_ALL=C ls /usr/share/wayland-sessions)" = "$(printf 'hyprland-uwsm.desktop\nhyprland.desktop\noni-blue-safe.desktop')" ]
test -x /usr/libexec/oni-blue/safe-mode && sh -n /usr/libexec/oni-blue/safe-mode && sh -n /usr/libexec/oni-blue/safe-mode-note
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
rpm -q waydroid
# Where waydroid init downloads Android from (Fedora's package leaves both empty)
grep -q '^system_channel = https://' /usr/share/waydroid-extra/channels.cfg && grep -q '^vendor_channel = https://' /usr/share/waydroid-extra/channels.cfg
test -x /usr/bin/oni-android || { echo "FAIL: oni-android not executable"; exit 1; }
bash -n /usr/bin/oni-android
test -f /usr/lib/systemd/system/oni-android-setup.service && test -f /usr/lib/systemd/user/oni-android-apps.path && test -f /usr/lib/systemd/user/oni-android-apps.service
# The Android apps window: its launcher entry, its opener and its QML
test -x /usr/libexec/oni-blue/android-app && test -f /usr/share/oni-blue/android/shell.qml
desktop-file-validate /usr/share/applications/oni-blue-android.desktop
grep -q 'oni-android-app' /usr/share/oni-blue/hypr/rules.lua
grep -q 'oni-file-dialogs' /usr/share/oni-blue/hypr/rules.lua   # Dux Files' open/save dialogs float
grep -q '^setup-android' /usr/share/oni-blue/just/oni-blue.just   # the docs name it
# Wallpapers app (docs/MAINTAINING.md -> Wallpapers app)
test -x /usr/libexec/oni-blue/wallpapers && test -s /usr/share/oni-blue/wallpapers-app/shell.qml
python3 -c "import ast; ast.parse(open('/usr/libexec/oni-blue/wallpapers').read())"
desktop-file-validate /usr/share/applications/com.onitsoga.OniBlue.Wallpapers.desktop
desktop-file-validate /usr/share/applications/com.onitsoga.OniBlue.TitleBars.desktop
test -f /usr/lib/systemd/user/oni-wallpaper-next.path && test -f /usr/lib/systemd/user/oni-wallpaper-next.service
grep -q 'ConditionPathExists=%S/oni-blue/wallpaper-next.json' /usr/lib/systemd/user/oni-wallpaper-next.service   # never runs without a pending choice
grep -q 'oni-wallpapers-app' /usr/share/oni-blue/hypr/rules.lua
# The same lock and seen list as wallpaper-any, or a deleted Any link comes back
grep -q 'wallpaper-any.seen' /usr/libexec/oni-blue/wallpapers && grep -q 'SEEN.lock' /usr/libexec/oni-blue/wallpaper-any
# Never modify DMS: wallpapers only through its IPC, and its session.json is never written
grep -q "dms_ipc('wallpaper', 'set'" /usr/libexec/oni-blue/wallpapers
( ! grep -n 'usr/share/quickshell/dms' /usr/libexec/oni-blue/wallpapers )
( ! grep -n 'write_atomic(SESSION' /usr/libexec/oni-blue/wallpapers )
# DMS's formats: the app accepts what DMS lists
for e in jpg jpeg png webp gif bmp avif jxl heif exr svg; do
    grep -q "\"$e\"" /usr/share/quickshell/dms/Common/WallpaperFormats.js || { echo "FAIL: DMS dropped .$e: update IMAGE_EXT in the wallpapers helper and wallpaper-any"; exit 1; }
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
wd_state="$(systemctl is-enabled waydroid-container.service 2>/dev/null || true)"
echo "waydroid-container: ${wd_state:-unknown}"
[ "$wd_state" != enabled ] || { echo "FAIL: Android must stay off until chosen"; exit 1; }
# Android needs the binder driver in the kernel (warn only: checked again in the VM)
kcfg="$(ls /usr/lib/modules/*/config 2>/dev/null | head -n1 || true)"
if [ -n "$kcfg" ] && grep -E '^CONFIG_ANDROID_BINDER(FS|_IPC)=' "$kcfg"; then :; else
  echo "WARNING: no Android binder setting found in kernel config (${kcfg:-none})"; fi
test -L /etc/systemd/system/timers.target.wants/oni-flatpak-update.timer
( ! grep -qx com.valvesoftware.Steam /usr/share/oni-blue/flatpaks.list )   # Steam is offered, not forced
( ! grep -qx org.mozilla.firefox /usr/share/oni-blue/flatpaks.list )   # No Firefox: Helium is the browser; Firefox is one click in Bazaar
# Keyboard shortcuts ship as DMS's own binds file
grep -q 'cycle_next' /etc/skel/.config/hypr/dms/binds.lua
# Dux Files asks for its own blur; it ships off, so turn it on (or it shows glass with no blur)
jq -e '.blurEnabled == true and .floatingWindowTransparency < 1' /etc/skel/.config/dfiles/ui-settings.json
# No stray git data in what new users get
( ! find /etc/skel -name .git | grep -q . )
test -f /usr/lib/udev/rules.d/90-oni-blue-powercap.rules
# Brightness: DMS reaches desktop monitors over DDC/CI (/dev/i2c-N, for the active session)
test -f /usr/lib/modules-load.d/oni-blue-i2c-dev.conf
udevadm verify --resolve-names=never /usr/lib/udev/rules.d/60-oni-blue-ddc.rules >/dev/null
# New accounts: the brightness slider right after the volume slider; night light on
jq -e '[.controlCenterWidgets[].id] | index("brightnessSlider") == index("volumeSlider") + 1' \
  /etc/skel/.config/dms/settings.json
jq -e '.nightModeEnabled and .nightModeAutoEnabled and (has("nightModeTemperature") | not)' \
  /etc/skel/.local/state/dms/session.json
# One password prompt: DMS's own (a second agent would take the session first)
( ! rpm -q hyprpolkitagent >/dev/null )
test -L /etc/systemd/user/graphical-session.target.wants/oni-ups-check.service
# UPS plugin starts off (no upsc polling without a UPS); its bar entry stays on, so
# oni-setup-ups only has to enable the plugin through DMS's IPC
jq -e '.oniUps.enabled == false' /etc/skel/.config/dms/plugin_settings.json
jq -e '[.barConfigs[0].rightWidgets[] | objects | select(.id=="oniUps")][0].enabled == true' \
  /etc/skel/.config/dms/settings.json
test -f /etc/xdg/quickshell/dms-plugins/oniUps/plugin.json
test -x /usr/libexec/oni-blue/flatpak-install
test -x /usr/libexec/oni-blue/apps-status && sh -n /usr/libexec/oni-blue/apps-status
test -f /usr/lib/systemd/user/oni-apps-status.service && test -f /usr/lib/systemd/user/oni-apps-status.path
# Our user services skip the login screen: its user (greeter) runs user units too. By user,
# not group: "Sync" in DMS Settings -> Greeter puts people in the greeter group.
for u in /usr/lib/systemd/user/oni-*; do
  grep -q '^\[Install\]' "$u" && { grep -q '^ConditionUser=!greeter$' "$u" || { echo "$u: add ConditionUser=!greeter"; exit 1; }; }
done
( ! grep -rq 'ConditionGroup=!gdm' /usr/lib/systemd/user/ )
# Homebrew and the default browser
test -s /usr/share/homebrew.tar.zst
test -L /etc/systemd/system/multi-user.target.wants/brew-setup.service
test -L /etc/systemd/system/timers.target.wants/brew-upgrade.timer
test -L /etc/systemd/user/graphical-session.target.wants/oni-browser-setup.service
test -L /etc/systemd/user/timers.target.wants/oni-thorium-update.timer
# The installer's Browser screen and first login read one list: every entry complete,
# Flathub ones by app id, ids the browser picker knows
jq -e 'length >= 2 and all(.[]; (.id | test("^[a-z0-9_-]+$")) and .name and .text and .source
       and (.how | IN("homebrew", "flathub", "github", "vendor")) and .app) and any(.[]; .pick)' /usr/share/oni-blue/browsers.json >/dev/null
# Bazaar adds and removes the Flathub ones. Every other browser's card names the ujust
# command that removes it, and that command exists (owner, 2026-11-29)
jq -e 'all(.[]; .how == "flathub" or (.remove // "" | test("^ujust [a-z0-9-]+$")))' /usr/share/oni-blue/browsers.json >/dev/null
# Each Flathub browser carries Bazaar's rating and Flathub's verified flag for its card
# (scripts/check-browsers.py --write refreshes them)
jq -e 'all(.[]; .how != "flathub" or ((.bazaar | IN("Safe", "Low Risk", "Medium Risk", "High Risk")) and (.verified | type == "boolean")))' /usr/share/oni-blue/browsers.json >/dev/null
for r in $(jq -r '.[] | .remove // empty | sub("^ujust "; "")' /usr/share/oni-blue/browsers.json); do
  grep -q "^$r:" /usr/share/oni-blue/just/oni-blue.just
done
for x in browser-setup thorium-setup wait-online helium-setup flatpak-install; do test -x "/usr/libexec/oni-blue/$x"; bash -n "/usr/libexec/oni-blue/$x"; done
# Thorium starts through our launcher, which gives its web apps a lasting path
test -x /usr/libexec/oni-blue/thorium; sh -n /usr/libexec/oni-blue/thorium
grep -q 'CHROME_WRAPPER=/usr/libexec/oni-blue/thorium' /usr/libexec/oni-blue/thorium
grep -q 'Exec=$LAUNCHER' /usr/libexec/oni-blue/thorium-setup
# Browsers from their makers' signed RPMs (docs/MAINTAINING.md -> Browsers from their
# makers): never in the image, downloaded on the PC. The tool, its list, the pinned keys
# (each file holds exactly the keys the list pins), the units and their sandbox.
VBC=/usr/share/oni-blue/vendor-browsers.json
test -x /usr/libexec/oni-blue/vendor-browser
python3 -c "import ast; ast.parse(open('/usr/libexec/oni-blue/vendor-browser').read())"
test -x /usr/libexec/oni-blue/vendor-browser-user
bash -n /usr/libexec/oni-blue/vendor-browser-user
command -v gpg gpgv rpmkeys rpm2archive curl setfiles restorecon selinuxenabled update-desktop-database gtk-update-icon-cache systemd-run pkexec >/dev/null
mv --help | grep -q -- '--exchange'   # the in-place swap (renameat2), coreutils 9.5+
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
/usr/libexec/oni-blue/vendor-browser status --json | jq -e 'has("chrome") and has("edge") and has("vivaldi")' >/dev/null
# The installer's makers' browsers: in the list, for the processors it has repos for,
# with the maker's terms line and a privacy note (ONI-145), and their ujust recipes
jq -e --slurpfile c "$VBC" '[.[] | select(.how == "vendor")] | length > 0 and all(.[]; . as $b
       | $c[0].browsers[$b.app] as $e | $e != null and $b.id == $b.app and ($b.arches | length > 0)
       and all($b.arches[]; . as $a | $e.repos | has($a)) and ($b.terms | length > 0)
       and ($b.termsLinks | length > 0) and ($b.privacy | length > 0))' /usr/share/oni-blue/browsers.json >/dev/null
( ! jq -e 'any(.[]; .id == "chromium")' /usr/share/oni-blue/browsers.json >/dev/null )   # owner: unverified, no maker package
for r in $(jq -r '.[] | select(.how == "vendor") | "install-" + .id' /usr/share/oni-blue/browsers.json) browsers; do
  grep -q "^$r:" /usr/share/oni-blue/just/oni-blue.just
done
for u in oni-vendor-browsers.service oni-vendor-browsers-setup.service; do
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
grep -q '^Type=exec$' /usr/lib/systemd/system/oni-vendor-browsers-setup.service   # never holds boot
grep -q '^Type=oneshot$' /usr/lib/systemd/system/oni-vendor-browsers.service       # nothing stays running
test -L /etc/systemd/system/timers.target.wants/oni-vendor-browsers.timer
test -L /etc/systemd/system/multi-user.target.wants/oni-vendor-browsers-setup.service
# Its two /usr/local folders exist before it runs; first boot backs off and stops
grep -qx 'd /var/usrlocal/bin 0755 root root -' /usr/lib/tmpfiles.d/oni-vendor-browsers.conf
grep -qx 'd /var/usrlocal/share 0755 root root -' /usr/lib/tmpfiles.d/oni-vendor-browsers.conf
for l in RestartSteps=6 RestartMaxDelaySec=6h StartLimitBurst=8 RuntimeMaxSec=4h; do
  grep -qx "$l" /usr/lib/systemd/system/oni-vendor-browsers-setup.service
done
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
# Tailscale is an add-on: its unit ships unused, never enabled in the image
test -f /usr/share/oni-blue/tailscale/tailscaled.container && ! test -e /etc/containers/systemd/tailscaled.container
( ! rpm -q tailscale )
test -x /usr/libexec/oni-blue/self-test && bash -n /usr/libexec/oni-blue/self-test   # used by scripts/vm-check.sh
test -L /etc/systemd/user/timers.target.wants/oni-claude-desktop-update.timer
# Self-protection
test -L /etc/systemd/system/multi-user.target.wants/greenboot-healthcheck.service
test -x /etc/greenboot/check/required.d/10-oni-blue-desktop.sh
grep -q '01_repository_dns_check' /etc/greenboot/greenboot.conf   # offline boots must not roll back
for t in btrfs-scrub oni-disk-guard rpm-ostreed-automatic; do test -L "/etc/systemd/system/timers.target.wants/$t.timer"; done
for t in oni-disk-watch oni-housekeeping; do test -L "/etc/systemd/user/timers.target.wants/$t.timer"; done
grep -q '^BTRFS_SCRUB_MOUNTPOINTS="auto"' /etc/sysconfig/btrfsmaintenance
grep -q 'smart-warn' /etc/smartmontools/smartd.conf
grep -q '^AutomaticUpdatePolicy=stage' /etc/rpm-ostreed.conf
ujust --summary | grep -q 'check-health' && ujust --summary | grep -q 'clean-system'
# App downloads must never hold up boot (the desktop waits for boot to finish)
grep -q '^Type=exec$' /usr/lib/systemd/system/oni-flatpak-install.service
# DMS plugins must be real files, never links into another system
# No plugins in the home folder: ours are system plugins (below)
test ! -e /etc/skel/.config/dms/plugins
( ! find /etc/xdg/quickshell/dms-plugins -type l | grep -q . )
# Oni Blue's own plugins: DMS's system plugin folder, so they update with the OS
# and DMS skips its git update check. Home-folder plugins are off by policy
# (/usr/share/dms/cli-policy.json; `ujust dms-plugins on` writes /etc/dms/ to allow them).
test -f /etc/xdg/quickshell/dms-plugins/titleBars/plugin.json
test -f /etc/xdg/quickshell/dms-plugins/windowTransparency/plugin.json
# Window opacity and blur are DMS's (Settings → Hyprland, Theme → Surfaces). Ours must
# not set them, or DMS's slider stops working (owner, 2026-11-29). The bar button only
# sets DMS's own key; docs/MAINTAINING.md → "Frosted glass (handed to DMS)".
( ! grep -Eq 'active_opacity|inactive_opacity|blur *= *\{' /usr/share/oni-blue/hypr/general.lua )
[ -z "$(grep -E 'opacity *=|opaque *=|no_blur|blur *= *true' /usr/share/oni-blue/hypr/rules.lua | grep -v 'namespace = "rofi"' || true)" ]
( ! grep -q 'toggle-window-opacity\|hyprctl' /etc/xdg/quickshell/dms-plugins/windowTransparency/WindowTransparencyWidget.qml )
test ! -e /usr/bin/toggle-window-opacity
# Light or dark button: in the bar right after weather, before window transparency
test -f /etc/xdg/quickshell/dms-plugins/oniLightDark/plugin.json
jq -e '.oniLightDark.enabled == true' /etc/skel/.config/dms/plugin_settings.json >/dev/null
jq -e '[.barConfigs[0].centerWidgets[] | if type == "object" then .id else . end]
       | (index("weather") + 1) == index("oniLightDark") and (index("oniLightDark") + 1) == index("windowTransparency")' \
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
# otherwise only DMS's IPC). A new one must be added
# here on purpose. Only our
# own files count: one a package owns (DMS's own /usr/bin/dms) is skipped.
dms_touch=$(grep -rlE 'dms/(settings|plugin_settings|session)\.json' /usr/bin /usr/libexec/oni-blue \
    /usr/lib/systemd /etc/profile.d /etc/xdg/autostart /usr/share/oni-blue/just 2>/dev/null \
    | while read -r f; do rpm -qf "$f" >/dev/null 2>&1 || echo "$f"; done | sort | tr '\n' ' ')
[ "$dms_touch" = "/usr/bin/hyprbars-toggle /usr/bin/oni-setup-ups /usr/lib/systemd/user/oni-wallpaper-next.path /usr/libexec/oni-blue/ram-saver /usr/libexec/oni-blue/self-test /usr/share/oni-blue/just/oni-blue.just " ] \
    || { echo "FAIL: unexpected file names DMS's settings files: $dms_touch" >&2; exit 1; }
jq -e '.disable_user_plugins == true and .disable_registries == true' /usr/share/dms/cli-policy.json >/dev/null
test ! -e /etc/dms/cli-policy.json   # the user's override; never shipped
# Emoji picker: plugin, its data, typing, and the Super+. bind
test -f /etc/xdg/quickshell/dms-plugins/oniEmoji/plugin.json
test -s /usr/share/unicode/emoji/emoji-test.txt && command -v wtype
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
test -f $P/plugin.json && test -f $P/PresetsTab.qml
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
for l in ar bg de eo es fa fr he hu it ja ko nl pl pt ru sv tr uk vi zh_CN zh_TW; do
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
# Settings → Plugins lists switched-off plugins too (DMS's own cache key, seeded once)
jq -e '.pluginViewFilter == "all" and .configVersion == 3' /etc/skel/.cache/dms/cache.json >/dev/null
# Wisp (shortcut feedback): a system DMS plugin, on for new accounts
test -f /etc/xdg/quickshell/dms-plugins/wisp/plugin.json
jq -e .wisp.enabled /etc/skel/.config/dms/plugin_settings.json >/dev/null
grep -q __oni_wisp /usr/share/oni-blue/hypr/general.lua
test -f /etc/xdg/quickshell/dms-plugins/oniColorPicker/plugin.json
jq -e .oniColorPicker.enabled /etc/skel/.config/dms/plugin_settings.json >/dev/null
grep -q 'oni-color-picker pick' /etc/skel/.config/hypr/dms/binds.lua
# Web apps: labeled by browser and profile in the launcher (oniWebApps), on for new
# accounts. It reads the browser picker's scan, so that flag must be there.
test -f /etc/xdg/quickshell/dms-plugins/oniWebApps/plugin.json
test -f /etc/xdg/quickshell/dms-plugins/oniWebApps/OniWebApps.qml
test -f /etc/xdg/quickshell/dms-plugins/oniWebApps/OniWebAppsSettings.qml
jq -e .oniWebApps.enabled /etc/skel/.config/dms/plugin_settings.json >/dev/null
# It waits for DMS's session file through two of DMS's inner names: a rename would stop it quietly
grep -q 'property bool _hasLoaded' /usr/share/quickshell/dms/Common/SessionData.qml && grep -q 'property bool _parseError' /usr/share/quickshell/dms/Common/SessionData.qml
# It writes only through these DMS setters, so DMS stays the only writer of session.json
for f in hideApp showApp setAppOverride clearAppOverride; do grep -q "function $f" /usr/share/quickshell/dms/Common/SessionData.qml; done
# Kernel free-memory reserve (ONI-133): our value, overridable from /etc/sysctl.d
grep -qx 'vm.min_free_kbytes = 16384' /usr/lib/sysctl.d/60-oni-blue-memory.conf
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
command -v dbus-run-session >/dev/null && systemctl -q is-enabled dbus-broker.service
grep -q "dbus-run-session" /usr/lib/systemd/system/oni-flatpak-update.service
test -f /usr/share/wayland-sessions/hyprland-uwsm.desktop   # the Oni Blue session (greeter memory, tmpfiles oni-blue-greeter.conf)
# First boot and login: no wait for the whole boot, start-up screen, splash backdrop
grep -q '^Exec=uwsm start -g -1 ' /usr/share/wayland-sessions/hyprland-uwsm.desktop
test -L /etc/systemd/user/graphical-session.target.wants/oni-startup-screen.service
test -s /usr/share/oni-blue/startup/shell.qml && test -s /usr/share/oni-blue/mark/OniMark.qml
# Our apps and helper text speak the person's language (docs/MAINTAINING.md → Translations → Our apps)
chmod 0755 /usr/share/oni-blue/i18n/oni_i18n.py
test -s /usr/share/oni-blue/i18n/OniI18n.qml
test -x /usr/share/oni-blue/i18n/oni-tr
for a in startup wallpapers-app android browser-picker; do
    test -f "/usr/share/oni-blue/$a/OniI18n.qml"
    test -s "/usr/share/oni-blue/$a/translations/de.json"
done
[ "$(HOME=/nonexistent LANG=de_DE.UTF-8 /usr/share/oni-blue/i18n/oni-tr 'Not now')" = "Nicht jetzt" ]
for u in oni-boot-backdrop oni-splash-finish oni-preload; do systemctl -q is-enabled "$u.service"; done
test "$(wc -l < /usr/share/oni-blue/preload.list)" -gt 500
python3 -c 'import gi; gi.require_version("GdkPixbuf", "2.0"); from gi.repository import GdkPixbuf'   # boot-backdrop
grep -q 'SetBootProgressFunction' /usr/share/plymouth/themes/oni-blue/oni-blue.script   # real-time splash
grep -q '^NAME="Oni Blue DX"' /usr/lib/os-release
grep -q '^ID=oni-blue$' /usr/lib/os-release && grep -q '^ID_LIKE="fedora"$' /usr/lib/os-release
grep -q '^LOGO=oni-blue-logo$' /usr/lib/os-release
test -s /usr/share/icons/hicolor/scalable/apps/oni-blue-logo.svg
grep -q "^release = \"$FEDORA_VER\"$" /etc/containers/toolbox.conf
# Wallpapers: the DMS defaults exist, and each mode has its folder
test -s /usr/share/backgrounds/oni-blue/dark/oni-blue-procession-dark.png
test -s /usr/share/backgrounds/oni-blue/light/oni-blue-procession-light.png
for p in $(jq -r '.wallpaperPath, .wallpaperPathDark, .wallpaperPathLight' /etc/skel/.local/state/dms/session.json); do test -s "$p"; done
test -s /usr/share/icons/hicolor/scalable/apps/oni-blue.svg
test -s /usr/share/icons/hicolor/256x256/apps/fedora-logo-icon.png
# Welcome guide: its own window (WebKitGTK), so it opens before any browser is installed
test -s /usr/share/oni-blue/guide/index.html && test -f /usr/share/applications/com.onitsoga.OniBlue.Welcome.desktop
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
test -x /usr/libexec/oni-blue/gtk-first-apply && bash -n /usr/libexec/oni-blue/gtk-first-apply
test -f /usr/share/quickshell/dms/scripts/gtk.sh
grep -q 'apply)' /usr/share/quickshell/dms/scripts/gtk.sh && grep -q 'patch)' /usr/share/quickshell/dms/scripts/gtk.sh
test -d /usr/share/themes/adw-gtk3 && test -d /usr/share/themes/adw-gtk3-dark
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
test -x /usr/bin/oni-launcher && bash -n /usr/bin/oni-launcher
for k in '"SUPER + Super_L", hl.dsp.exec_cmd("oni-launcher toggle")' '"SUPER + SPACE", hl.dsp.exec_cmd("oni-launcher toggle")' '"SUPER + R", hl.dsp.exec_cmd("oni-launcher run")'; do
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
# Fedora's logo files now hold our mark (the SVG title says so)
grep -q '<title>Oni Blue' /usr/share/fedora-logos/fedora_logo.svg
grep -q '<title>Oni Blue' /usr/share/icons/hicolor/scalable/places/start-here.svg
LSI="$(lsinitrd "/usr/lib/modules/$KVER/initramfs.img")"
for f in oni-blue.script center.png comets.png ring-23.png tick-3-on.png wordmark.png; do
    grep "plymouth/themes/oni-blue/$f" <<<"$LSI" >/dev/null
done
# TPM + PIN unlock at start-up (ONI-117): systemd-cryptsetup and the TPM library it loads
grep -q 'usr/bin/systemd-cryptsetup$' <<<"$LSI" && grep -q 'libtss2-esys' <<<"$LSI"
grep -q '^Theme=oni-blue' /etc/plymouth/plymouthd.conf
grep -q 'rhgb' /usr/lib/bootc/kargs.d/10-oni-blue-splash.toml
rpm -q power-profiles-daemon && ! rpm -q tuned
test -f /etc/xdg/menus/hyprland-applications.menu
test -L /etc/systemd/user/graphical-session.target.wants/dms.service
test -d /usr/share/icons/Bibata-Modern-Classic
# Bibata is the system cursor default (DMS's "System Default" reads this key)
glib-compile-schemas /usr/share/glib-2.0/schemas 2>&1 | grep -v "are deprecated" || true
[ "$(gsettings get org.gnome.desktop.interface cursor-theme 2>/dev/null)" = "'Bibata-Modern-Classic'" ] \
  || { echo "FAIL: cursor-theme default is not Bibata" >&2; exit 1; }
[ "$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null)" = "'adw-gtk3-dark'" ] \
  || { echo "FAIL: gtk-theme default is not adw-gtk3-dark" >&2; exit 1; }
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
# Open and save dialogs: Dux Files' portal must exist for our portals.conf to name it
grep -q 'org.freedesktop.impl.portal.FileChooser=dfiles' /etc/xdg/xdg-desktop-portal/hyprland-portals.conf
grep -q 'Interfaces=.*org.freedesktop.impl.portal.FileChooser' /usr/share/xdg-desktop-portal/portals/dfiles.portal
grep -q '^default=hyprland;gtk' /usr/share/xdg-desktop-portal/hyprland-portals.conf \
    || { echo "FAIL: Hyprland's own portals.conf changed; check /etc/xdg/xdg-desktop-portal/hyprland-portals.conf still matches it" >&2; exit 1; }
desktop-file-validate /usr/share/applications/oni-browser-picker.desktop
test -s /usr/share/icons/hicolor/scalable/apps/oni-browser-picker.svg
# Mail and Maps in DMS Default apps (ONI-155): web mail and OpenStreetMap entries
chmod 0755 /usr/libexec/oni-blue/web-handler
desktop-file-validate /usr/share/applications/oni-webmail-gmail.desktop /usr/share/applications/oni-webmail-outlook.desktop /usr/share/applications/oni-webmaps-osm.desktop /usr/share/applications/oni-web-ask.desktop
# No site picked for you (privacy rule): until DMS Default apps sets one, a click asks
grep -qx 'x-scheme-handler/mailto=oni-web-ask.desktop' /usr/share/applications/hyprland-mimeapps.list
grep -qx 'x-scheme-handler/geo=oni-web-ask.desktop' /usr/share/applications/hyprland-mimeapps.list
test "$(/usr/libexec/oni-blue/web-handler --print osm geo:1,2)" = 'https://www.openstreetmap.org/?mlat=1&mlon=2#map=15/1/2'
# KeePassXC: the browser extension reaches it through this helper (Helium link in /etc/skel)
test -x /usr/bin/keepassxc-proxy
test -s /etc/skel/.config/net.imput.helium/NativeMessagingHosts/org.keepassxc.keepassxc_browser.json
STARSHIP_CONFIG=/usr/share/oni-blue/starship.toml starship print-config >/dev/null
# Title-bar plugin must be built for this exact Hyprland, or it won't load
test "$(cat /usr/lib64/hyprland/plugins/hyprbars.built-for)" = "$(rpm -q --qf '%{VERSION}' hyprland)"

# --- Cleanup: keep COPRs disabled in the shipped image -----------------
for c in "${COPRS[@]}"; do dnf5 -y copr disable "$c" || true; done
dnf5 clean all
# Build logs stay out of the shipped image (they hold nothing personal,
# but a clean /var keeps every install identical)
rm -f /var/log/dnf5.log* /var/lib/dnf/system-repo.lock

# The first-login app picker (oni-extras) was removed; make sure it can't come back
test ! -e /usr/bin/oni-extras
test ! -e /usr/lib/systemd/user/oni-welcome.service   # (the app picker's; the guide's is oni-welcome-guide)
# Notification buttons and helpers start apps with launch, so the app outlives the job
test -x /usr/libexec/oni-blue/launch
( ! grep -rn 'setsid -f' /usr/libexec/oni-blue /usr/bin/oni-android )
# DMS stays exactly as packaged: we change what it reads (os-release, icons), not DMS
test -z "$(rpm -V dms | grep -v ' /etc/')"
# RAM saver uses these DMS keys: a DMS update that renames one must fail here, not later
for k in frameEnabled frameBlurEnabled blurEnabled hyprlandWindowOpacity; do
    grep -q "^    $k: {" /usr/share/quickshell/dms/Common/settings/SettingsSpec.js
done
/usr/libexec/oni-blue/ram-saver recommend >/dev/null
# DMS reads its shell from the dms package's own folder on disk (48 MB less RAM per user
# than unpacking it into /run/user, see dms.service.d/10-oni-blue.conf). Only that one
# folder, owned by the package, unchanged (rpm -V above), same version as the program,
# and nothing else points DMS elsewhere (no other DMS_SHELL_DIR, no ExecStart with -c).
[ "$(grep -rh DMS_SHELL_DIR /usr/lib/systemd/user/dms.service.d)" = 'Environment=DMS_SHELL_DIR=/usr/share/quickshell/dms' ]
( ! grep -rq '^ExecStart' /usr/lib/systemd/user/dms.service.d )
[ "$(rpm -qf --qf '%{NAME}' /usr/share/quickshell/dms/shell.qml)" = dms ]
[ "$(sed 's/^v//' /usr/share/quickshell/dms/VERSION)" = "$(rpm -q --qf '%{VERSION}' dms)" ]
# Title bars: Auto by default; our picks (Ghostty and our Quickshell windows a bar) are a
# system default the user's hyprbars-user.txt overrides (ONI-163)
grep -qP '^com\\\.mitchellh\\\.ghostty\tbar$' /usr/share/oni-blue/hypr/hyprbars-defaults.txt
grep -qP '^org\\\.quickshell\tbar\tWallpapers$' /usr/share/oni-blue/hypr/hyprbars-defaults.txt
grep -qP '^\[Ww\]aydroid\(\\\.\.\*\)\?\tbar$' /usr/share/oni-blue/hypr/hyprbars-defaults.txt   # Android apps get a bar
grep -q 'hyprbars-defaults.txt' /usr/share/oni-blue/hypr/general.lua
( ! grep -qvP '^#' /etc/skel/.config/hypr/hyprbars-user.txt )
test -x /usr/bin/hyprbars-toggle && bash -n /usr/bin/hyprbars-toggle
( ! grep -qi zenity /usr/bin/hyprbars-toggle )   # title bars are set in DMS → Title bars only (owner, 2026-11-30)
desktop-file-validate /usr/share/applications/com.onitsoga.OniBlue.TitleBars.desktop
# Emoji picker reads its list on the first search (DMS doesn't refresh on late loads)
grep -q 'ensureLoaded()' /etc/xdg/quickshell/dms-plugins/oniEmoji/OniEmoji.qml
test -s /usr/share/unicode/cldr/common/annotations/en.xml   # emoji keywords (cldr-emoji-annotation)
