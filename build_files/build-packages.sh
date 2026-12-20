#!/usr/bin/env bash
# Packages and pinned downloads: the slow, rarely changing part of the image, in its own
# layer (Containerfile), so editing system_files or build.sh reuses it instead of
# installing and downloading everything again. Only packages.txt, hyprland-pins.sh and
# this file change it. It sees no system_files except the few the Containerfile copies
# in first (sysusers, greetd config). docs/MAINTAINING.md -> Fast rebuilds.
set -euo pipefail
trap 'echo "FAIL: build-packages.sh line $LINENO: $BASH_COMMAND" >&2' ERR

# Every download tries again on a passing server error (2026-11-30: a GitHub HTTP 618
# stopped a build that worked a minute later). Checksums below still check each file.
curl() { command curl --retry 4 --retry-all-errors --retry-delay 5 --connect-timeout 20 "$@"; }

# Slow mirrors (COPR's pulp server): wait and retry instead of failing the build
# (2026-12-02: CI and a local build failed on "All mirrors were tried"). Build only.
mkdir -p /etc/dnf/libdnf5.conf.d
printf '[main]\nretries=10\ntimeout=120\nminrate=100\nkeepcache=1\n' > /etc/dnf/libdnf5.conf.d/90-oni-build.conf
# A whole install tries 3 times, a minute apart; downloaded packages are kept between tries
dnf_install() { local i; for i in 1 2 3; do dnf5 -y install "$@" && return 0; echo "dnf install failed (try $i of 3), waiting 60 s"; sleep 60; done; return 1; }

COPRS=(
  nett00n/hyprland   # Hyprland, uwsm (not in official Fedora repos)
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
# Hyprland at the exact versions the title bars are built for (pinned, owner 2026-12-02)
source /ctx/hyprland-pins.sh
hypr_pins_available "${HYPR_RPMS[@]}"
PKGS+=("${HYPR_RPMS[@]}")
# The login screen's users get fixed numbers (/etc/sysusers.d), made before their
# packages would make them with whatever number is free
systemd-sysusers /etc/sysusers.d/dms-greeter.conf /etc/sysusers.d/greetd.conf
dnf_install "${PKGS[@]}"
rpm -q "${HYPR_RPMS[@]}"   # exactly the pins, nothing newer
# AI tools (docs/MAINTAINING.md -> AI tools). Node's HTML docs (76 MB, a weak dependency)
# go. uv may fetch the older Python a tool asks for: Fedora sets "manual", and then
# `uvx` stops at any tool that doesn't run on the newest Python yet.
! rpm -q nodejs26-docs >/dev/null || dnf5 -y remove nodejs26-docs
sed -i 's/^python-downloads = "manual"$/python-downloads = "automatic"/' /etc/uv/uv.toml
grep -qx 'python-downloads = "automatic"' /etc/uv/uv.toml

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

# --- Low RAM: power-profiles-daemon instead of tuned + tuned-ppd (same D-Bus API for
# DMS's power-mode toggle, ~75 MB less). Enabled in build.sh.
dnf5 -y swap tuned-ppd power-profiles-daemon
dnf5 -y remove tuned

# One task manager: the DMS system monitor (GNOME System Monitor would be a second one)
dnf5 -y remove gnome-system-monitor

# One firewall: Oni Blue's own nftables rules (oni-firewall). firewalld was installed but off
# since 2026-12-01; out since 2026-12-20 (owner), so DMS hides its Firewall page, which only
# drives firewalld or ufw and said no rules applied. `rpm-ostree install firewalld` brings it
# back for anyone who wants it (docs/MAINTAINING.md -> Firewall).
dnf5 -y remove firewalld python3-firewall firewalld-filesystem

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
# a restart). GNOME Web is the browser; anyone can add Firefox from Bazaar. fedora-chromium-config-gnome
# makes Chrome and Chromium install the GNOME Shell extension; there's no GNOME here.
for p in rygel gnome-software firefox firefox-langpacks gnome-tour fedora-chromium-config-gnome; do if rpm -q "$p" >/dev/null; then dnf5 -y remove "$p"; fi; done

# --- Cursor not packaged in Fedora (fetched from the upstream release) ---
# (No Nerd Font download: Ghostty has JetBrains Mono and Nerd Font icons built in,
#  and Fedora's jetbrains-mono-fonts covers other apps. Saves 233 MB.)
mkdir -p /usr/share/icons
# Pinned to a release and checked, like the fonts below (Renovate doesn't watch this one)
BIBATA_VER=v2.0.7
curl -fsSL -o /tmp/bibata.tar.xz "https://github.com/ful1e5/Bibata_Cursor/releases/download/$BIBATA_VER/Bibata-Modern-Classic.tar.xz"
echo "7d3495864e5bbef02f5e77de760b2905903b63c71495a78ef6306d19a3b556d8  /tmp/bibata.tar.xz" | sha256sum -c -
tar -xJf /tmp/bibata.tar.xz -C /usr/share/icons; rm -f /tmp/bibata.tar.xz

# --- Papirus icons (owner, 2026-12-02): Papirus-Dark in dark mode, Papirus-Light in light
# mode (DMS's iconThemeDark/Light in skel; Papirus-Dark is GTK's default icon-theme).
# From upstream's release: Fedora's papirus-icon-theme lags by more than a year, and
# Papirus adds icons for new apps every month. Its own install.sh only copies these three.
PAPIRUS_VER=20260801
curl -fsSL -o /tmp/papirus.tar.gz "https://github.com/PapirusDevelopmentTeam/papirus-icon-theme/archive/refs/tags/$PAPIRUS_VER.tar.gz"
echo "646f622e9e7e9e65eef9d0ab58999d4920ddb33d98e6a75232627cfe3bd508f9  /tmp/papirus.tar.gz" | sha256sum -c -
tar -xzf /tmp/papirus.tar.gz -C /tmp
for t in Papirus Papirus-Dark Papirus-Light; do
    cp -a "/tmp/papirus-icon-theme-$PAPIRUS_VER/$t" /usr/share/icons/
    gtk-update-icon-cache -f -q "/usr/share/icons/$t"
done
install -Dm644 "/tmp/papirus-icon-theme-$PAPIRUS_VER/LICENSE" /usr/share/licenses/papirus-icon-theme/LICENSE
rm -rf /tmp/papirus.tar.gz "/tmp/papirus-icon-theme-$PAPIRUS_VER"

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

# --- Dictation: Voxtype (MIT, peteonrails/voxtype), x86 only (no ARM package yet) ----
# The author's own Fedora RPM. It has no signature, so we pin its checksum (GitHub's digest
# for the asset matched it, 2026-12-07). It holds every build of Voxtype (1 GB); we keep
# the CPU (AVX2) build, its GGUF worker, the Quickshell and GTK waveform, the tray and the
# settings, and leave out CUDA, ROCm, ONNX, AVX-512, Vulkan and the pre-2013 build (about
# 62 MB left). /usr/bin/voxtype picks AVX-512 only when that file is there, so AVX-512
# PCs run the AVX2 build. --excludepath takes whole paths (a folder or a file), not
# prefixes. Off until the person turns it on (/usr/libexec/oni-blue/dictation,
# Alt+Space). docs/MAINTAINING.md -> Dictation. To update: version and sum together, the
# list below against `rpm -qpl`, then the VM check (scripts/vm-checks/run.sh dictation).
VT_VER=1.3.2
VT_SUM=05f5c0969f42864bcaacc0fb56293ce2ec61b113be10fe98fa1bccf8753e2c08
if [ "$(uname -m)" = x86_64 ]; then
    curl -fsSL --retry 3 -o /tmp/voxtype.rpm \
        "https://github.com/peteonrails/voxtype/releases/download/v$VT_VER/voxtype-$VT_VER-1.x86_64.rpm"
    echo "$VT_SUM  /tmp/voxtype.rpm" | sha256sum -c -
    VT_X=()
    for p in cuda-12 cuda-13 migraphx voxtype-avx512 voxtype-baseline voxtype-vulkan \
        voxtype-gguf-worker-avx512 voxtype-gguf-worker-vulkan voxtype-gguf-worker-onnx-avx2 \
        voxtype-gguf-worker-onnx-avx512 voxtype-onnx-avx2 voxtype-onnx-avx512 voxtype-onnx-cuda-12 \
        voxtype-onnx-cuda-13 voxtype-onnx-migraphx voxtype-onnx-rocm; do
        VT_X+=(--excludepath=/usr/lib/voxtype/$p)
    done
    # Settings plugins for other desktops (/usr/share/voxtype/*-plugin) stay out too
    for d in $(rpm -qpl /tmp/voxtype.rpm | sed -n 's|^\(/usr/share/voxtype/[^/]*-plugin\)\(/.*\)\{0,1\}$|\1|p' | sort -u); do
        VT_X+=(--excludepath="$d")
    done
    rpm -i --nosignature "${VT_X[@]}" /tmp/voxtype.rpm
    ( ! ls -d /usr/share/voxtype/*-plugin 2>/dev/null )
    rm -f /tmp/voxtype.rpm
    # Not in the launcher: Voxtype's own settings app saves through pkexec to swap its
    # program files, which can't work on a read-only /usr ("pkexec exited with exit
    # status 1", owner, 2026-12-07), and Meetings needs it running. Our Dictation entry
    # (com.onitsoga.OniBlue.Dictation) turns it on instead.
    for f in /usr/share/applications/voxtype-configure.desktop /usr/share/applications/voxtype-meetings.desktop; do
        sed -i '/^\[Desktop Entry\]$/a NoDisplay=true' "$f"
    done
    # While it types, no other shortcut runs, even with Alt still held from Alt+Space:
    # dictation typing/typed switch Hyprland into the oni-dictation submap and back (its
    # own example hooks, which this replaces, use Hyprland's old dispatch syntax)
    # No notification with the text after each dictation: it's typed where you look already
    # (owner, 2026-12-08). "No speech heard" still says so.
    # The lighter English model (owner, 2026-12-08: "a lighter mode or a faster mode would be
    # better too for default"): tiny.en, 75 MB. On whisper.cpp's 11 s sample it typed every
    # word in 4 of 4 runs, done 0.5 s after the stop press against base.en's 0.95-1.0 s
    # (base.en once wrote "asked"); it leaves out more commas. Other languages keep the
    # multilingual base (dictation turn_on). Live typing (whisper.streaming) stays off:
    # Voxtype 1.3.2 doesn't type the words it hasn't settled yet when you press stop (every
    # VM run that stopped right after the last word lost one to three; upstream #1202, #933,
    # PR #1195). Dictation settings turns it on.
    sed -i -e 's|^# pre_output_command = .*|pre_output_command = "/usr/libexec/oni-blue/dictation typing"|' \
        -e 's|^# post_output_command = .*|post_output_command = "/usr/libexec/oni-blue/dictation typed"|' \
        -e 's|^on_transcription = true$|on_transcription = false|' \
        -e 's|^model = "base.en"$|model = "tiny.en"|' \
        /etc/voxtype/config.toml
fi

# --- Cleanup: keep COPRs disabled in the shipped image -----------------
for c in "${COPRS[@]}"; do dnf5 -y copr disable "$c" || true; done
# No `dnf5 clean all`: /var/cache/libdnf5 is the Containerfile's cache mount, never in
# the image, and keeping it means the next build downloads only what changed
rm -f /etc/dnf/libdnf5.conf.d/90-oni-build.conf   # build-only download retries
rm -f /var/log/dnf5.log* /var/lib/dnf/system-repo.lock
