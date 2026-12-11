#!/usr/bin/env bash
# Adds NVIDIA's driver to the DX image. Runs inside nvidia/Containerfile's build, with
# Universal Blue's driver image mounted at /tmp/akmods-rpms (+ /tmp/kernel-rpms).
#   VARIANT=nvidia          the current driver (KMOD_REPO=nvidia, open modules)
#   VARIANT=nvidia-legacy   the 580 series (KMOD_REPO=nvidia-lts, closed modules)
set -euo pipefail
case "${VARIANT:-}" in
  nvidia) want=nvidia; label=NVIDIA ;;
  nvidia-legacy) want=nvidia-lts; label="NVIDIA legacy" ;;
  *) echo "VARIANT must be nvidia or nvidia-legacy" >&2; exit 1 ;;
esac
R=/tmp/akmods-rpms
# KERNEL_VERSION (with the arch), NVIDIA_AKMOD_VERSION, KMOD_REPO
# shellcheck disable=SC1091
. "$R/kmods/nvidia-vars"
[ "$KMOD_REPO" = "$want" ] || { echo "$VARIANT needs the $want driver image, got $KMOD_REPO" >&2; exit 1; }

mapfile -t kernels < <(ls /usr/lib/modules)
[ "${#kernels[@]}" = 1 ] || { echo "Expected one kernel, found: ${kernels[*]}" >&2; exit 1; }

# --- The kernel the driver was built for ------------------------------------
# A driver loads only on the exact kernel it was built for. Normally Universal Blue has
# a build for DX's kernel and nothing changes here. When Fedora's kernel moved first,
# take the kernel the driver was built for (Bluefin and Bazzite always do).
if [ "${kernels[0]}" != "$KERNEL_VERSION" ]; then
  echo "DX has kernel ${kernels[0]}, the driver was built for $KERNEL_VERSION: switching kernels"
  hooks=/usr/lib/kernel/install.d off=/tmp/kernel-hooks-off
  mkdir -p "$off"
  # They would build an initramfs per package; the one below is built once
  for h in 05-rpmostree.install 50-dracut.install; do [ ! -e "$hooks/$h" ] || mv "$hooks/$h" "$off/"; done
  mapfile -t pkgs < <(rpm -qa --qf '%{NAME}\n' 'kernel*' | grep -xE 'kernel|kernel-core|kernel-modules(-core|-extra)?')
  rpm -e --nodeps "${pkgs[@]}"
  rm -rf "/usr/lib/modules/${kernels[0]}"
  files=()
  for p in "${pkgs[@]}"; do files+=("/tmp/kernel-rpms/$p-$KERNEL_VERSION.rpm"); done
  dnf5 -y install "${files[@]}"
  mv "$off"/* "$hooks/"
  rmdir "$off"
fi
KVER="$(ls /usr/lib/modules)"
[ "$KVER" = "$KERNEL_VERSION" ]

# --- NVIDIA's driver: Universal Blue's own install script --------------------
# The same script Bluefin and Bazzite run. MULTILIB=0: Steam is a Flatpak with its own
# 32-bit libraries. IMAGE_NAME other than silverblue: no supergfxctl daemon.
# The script turns on a COPR, and dnf's COPR tool finds the Fedora version from
# os-release's ID, which is ours ("oni-blue"): it says fedora while the script runs.
cp /usr/lib/os-release /tmp/os-release.oni
sed -i 's/^ID=oni-blue$/ID=fedora/' /usr/lib/os-release
AKMODNV_PATH="$R" MULTILIB=0 IMAGE_NAME=oni-blue bash "$R/ublue-os/nvidia-install.sh"
cp /tmp/os-release.oni /usr/lib/os-release
rm -f /tmp/os-release.oni /etc/yum.repos.d/_copr:copr.fedorainfracloud.org:ublue-os:staging.repo
grep -qx 'ID=oni-blue' /usr/lib/os-release

# Persistence keeps the card awake: a laptop's NVIDIA chip could never power off.
# Desktops don't need it either (Bazzite turns it off too). Masked, not only disabled:
# the current driver's nvidia-persistenced package has a udev rule that starts it whenever
# the card shows up (SYSTEMD_WANTS), which a disable can't stop. `systemctl unmask` undoes it.
systemctl disable nvidia-persistenced.service
systemctl mask nvidia-persistenced.service
# The 580 series still suspends through these (the current driver uses the kernel's own)
if [ "$VARIANT" = nvidia-legacy ]; then
  for u in nvidia-suspend nvidia-resume nvidia-hibernate; do
    [ ! -e "/usr/lib/systemd/system/$u.service" ] || systemctl enable "$u.service"
  done
fi
# Steam's Flatpak needs the matching NVIDIA part for each driver (nvidia/system_files)
[ ! -e /usr/lib/systemd/system/oni-nvidia-flatpak-sync.service ] || systemctl enable oni-nvidia-flatpak-sync.service
# nvidia-settings' autostart loads saved X11 settings (NV-CONTROL). Hyprland is Wayland,
# with nothing for it to load into, and on a PC without the card it fails at every login
# (a failed user service). The app itself stays.
rm -f /etc/xdg/autostart/nvidia-settings-load.desktop

# --- Boot: NVIDIA's driver, never the open-source one ------------------------
# No initcall_blacklist=simpledrm (Bluefin has it): if NVIDIA's driver can't load, the
# basic display driver still shows a picture instead of a black screen.
printf 'blacklist nouveau\nblacklist nova_core\n' > /usr/lib/modprobe.d/50-oni-nvidia-no-nouveau.conf
mkdir -p /usr/lib/bootc/kargs.d
if [ "$VARIANT" = nvidia-legacy ]; then
  echo 'kargs = ["rd.driver.blacklist=nouveau,nova_core", "nvidia-drm.modeset=1"]'
else
  echo 'kargs = ["rd.driver.blacklist=nouveau,nova_core"]'
fi > /usr/lib/bootc/kargs.d/00-oni-nvidia.toml
# The initramfs again, now with NVIDIA's driver (Universal Blue's dracut setting loads
# Intel and AMD graphics first, so browsers keep hardware video on laptops)
dracut --no-hostonly --kver "$KVER" --reproducible --zstd --add ostree -f "/usr/lib/modules/$KVER/initramfs.img"
chmod 0600 "/usr/lib/modules/$KVER/initramfs.img"

# --- Which image this is (fastfetch, ujust graphics, the installer) ----------
OSR=/usr/lib/os-release
IMG="oni-blue-dx-$VARIANT"
sed -i -e '/^IMAGE_ID=/d' -e "s/^VARIANT=.*/VARIANT=\"DX, $label\"/" -e "s/^VARIANT_ID=.*/VARIANT_ID=$IMG/" $OSR
echo "IMAGE_ID=$IMG" >> $OSR

# --- Checks: fail the build if a piece is missing -----------------------------
rpm -q kmod-nvidia nvidia-driver nvidia-kmod-common egl-wayland libva-nvidia-driver nvidia-container-toolkit
[ "$(rpm -q --qf '%{VERSION}' kmod-nvidia)" = "$(rpm -q --qf '%{VERSION}' nvidia-driver)" ]
modinfo -k "$KVER" nvidia >/dev/null
# Signed with the key Oni Blue enrolls for Secure Boot (the same file in every image).
# sign-file names the key by the certificate's serial number, so compare that.
key="$(openssl x509 -inform der -in /usr/share/oni-blue/secureboot/ublue-akmods.der -noout -serial | cut -d= -f2)"
sig="$(modinfo -k "$KVER" -F sig_key nvidia | tr -d ': ')"
[ -n "$key" ] && [ "$sig" = "$key" ] || { echo "nvidia.ko is signed by '$sig', not Universal Blue's key $key" >&2; exit 1; }
# (into a file: grep -q on a pipe stops early, and pipefail counts lsinitrd's SIGPIPE)
lsinitrd "/usr/lib/modules/$KVER/initramfs.img" > /tmp/initrd.list
grep -q '/nvidia\.ko' /tmp/initrd.list || { echo "No NVIDIA driver in the initramfs" >&2; exit 1; }
rm -f /tmp/initrd.list
grep -q 'force_drivers.*i915 amdgpu nvidia' /usr/lib/dracut/dracut.conf.d/99-nvidia.conf
grep -rqs 'NVreg_PreserveVideoMemoryAllocations=1' /usr/lib/modprobe.d /etc/modprobe.d || { echo "NVIDIA won't keep video memory over suspend" >&2; exit 1; }
# Sleep: the open kernel modules (the current driver) keep video memory through suspend
# by themselves (NVIDIA's powermanagement.html), so that package ships no nvidia-suspend
# services. The 580 series is the closed driver: it needs those services.
if [ "$VARIANT" = nvidia-legacy ]; then
  systemctl is-enabled -q nvidia-suspend.service; systemctl is-enabled -q nvidia-resume.service
else
  modinfo -k "$KVER" -F license nvidia | grep -x 'Dual MIT/GPL' >/dev/null \
    || { echo "NVIDIA: not the open kernel modules, so sleep needs nvidia-suspend.service" >&2; exit 1; }
fi
# Never started, not even by the package's udev rule (masked; the card can power off)
[ "$(systemctl is-enabled nvidia-persistenced.service 2>/dev/null)" = masked ]
grep -qx "IMAGE_ID=$IMG" $OSR; grep -qx "VARIANT_ID=$IMG" $OSR
grep -q nouveau /usr/lib/bootc/kargs.d/00-oni-nvidia.toml
[ ! -e /etc/xdg/autostart/nvidia-settings-load.desktop ]
# CDI refresh only with the driver loaded (nvidia/system_files): else it fails, no card
grep -qx 'ConditionPathExists=/proc/driver/nvidia/version' /usr/lib/systemd/system/nvidia-cdi-refresh.service.d/50-oni-driver-loaded.conf
# Checks for nvidia/system_files
VARIANT="$VARIANT" bash /ctx/checks.sh
echo "NVIDIA: $(rpm -q --qf '%{VERSION}' nvidia-driver) on $KVER, $IMG"
# The image's own packages now include NVIDIA's: dnf may not remove them (dnf-door)
/usr/libexec/oni-blue/base-packages
grep -qx nvidia-driver /etc/dnf/protected.d/oni-blue.conf
# What's new: every package's version and Fedora's security fixes in this image, NVIDIA's driver included, for
# comparing two versions on a PC (oni_updates.py, docs/RELEASES.md -> Release notes).
# Fedora's advisories need its update metadata: without it the file still lists packages.
python3 -I /usr/share/oni-blue/updates/oni_updates.py write
python3 -I -c 'import json, sys; d = json.load(open("/usr/share/oni-blue/packages.json")); p = d["packages"]; sys.exit(0 if all(p.get(n) for n in ("kernel", "nvidia-driver")) and isinstance(d["security"], (list, type(None))) else "packages.json: packages missing")'
