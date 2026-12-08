#!/usr/bin/env bash
# Build checks for nvidia/system_files, the NVIDIA images' own files. nvidia/build.sh runs
# this last, inside the image build, with VARIANT=nvidia or nvidia-legacy. The same files
# are tested offline (fake sysfs and flatpak) by scripts/test-graphics/run.sh.
set -euo pipefail
: "${VARIANT:?VARIANT must be nvidia or nvidia-legacy}"

# Steam's Flatpak after a driver update: the matching part from Flathub, at boot
f=/usr/libexec/oni-blue/nvidia-flatpak-sync
test -x "$f"; bash -n "$f"
u=/usr/lib/systemd/system/oni-nvidia-flatpak-sync.service
grep -qx 'ConditionPathExists=/sys/module/nvidia/version' "$u"
grep -qx 'After=network-online.target' "$u"
test -L /etc/systemd/system/multi-user.target.wants/oni-nvidia-flatpak-sync.service

# Video on the card for PCs with only NVIDIA graphics: uwsm sources this after
# /etc/xdg/uwsm/env-hyprland. LIBVA_DRIVER_NAME=nvidia picks NVIDIA's VA-API driver.
e=/etc/xdg/uwsm/env-hyprland.d/nvidia
sh -n "$e"
grep -q 'export LIBVA_DRIVER_NAME="${LIBVA_DRIVER_NAME:-nvidia}"' "$e"
rpm -ql libva-nvidia-driver | grep '/nvidia_drv_video\.so$' >/dev/null

# ujust graphics, the installer and the login notice (from the DX image) see this image as
# its own variant. In the build there's no booted system, so graphics reads os-release.
test -x /usr/libexec/oni-blue/graphics
[ "$(/usr/libexec/oni-blue/graphics --json | jq -r .variant)" = "$VARIANT" ]
test -L /etc/systemd/user/graphical-session.target.wants/oni-graphics-check.service
test -s /usr/share/oni-blue/secureboot/ublue-akmods.der
command -v mokutil >/dev/null
echo "nvidia/checks.sh: OK ($VARIANT)"
