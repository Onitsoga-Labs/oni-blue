#!/bin/bash
# Turns the Oni Blue image into a bootable live installer (see Containerfile).
set -xeuo pipefail
ARCH="$(uname -m)"

# --- Live boot: the dmsquash-live initramfs and the ISO's boot files ----------------
case "$ARCH" in
  x86_64)  dnf5 -y install dracut-live grub2-efi-x64-cdboot ;;
  aarch64) dnf5 -y install dracut-live grub2-efi-aa64-cdboot ;;
esac
# image-builder uses this image as its toolbox while it writes the ISO
dnf5 -y install squashfs-tools xorriso isomd5sum dosfstools mtools erofs-utils
cat > /usr/lib/dracut/dracut.conf.d/40-oni-live.conf <<'CONF'
compress="zstd"
add_dracutmodules+=" dmsquash-live dmsquash-live-autooverlay "
CONF
KVER="$(ls /usr/lib/modules | head -1)"
DRACUT_NO_XATTR=1 dracut --no-hostonly --reproducible --force --zstd --add "ostree dmsquash-live" \
    "/usr/lib/modules/$KVER/initramfs.img" "$KVER"
# shim + GRUB for the ISO (image-builder reads them from /boot/efi)
mkdir -p /boot/efi && cp -ra /usr/lib/efi/*/*/EFI /boot/efi

# --- ISO layout: label and boot menu -------------------------------------------------
LABEL=Oni-Blue-Installer
for d in /usr/lib/bootc-image-builder /usr/lib/image-builder/bootc; do
  mkdir -p "$d"
  cat > "$d/iso.yaml" <<YAML
label: "$LABEL"
grub2:
  timeout: 3
  entries:
    - name: "Install Oni Blue"
      linux: "/images/pxeboot/vmlinuz quiet rhgb splash root=live:CDLABEL=$LABEL rd.live.image enforcing=0"
      initrd: "/images/pxeboot/initrd.img"
    - name: "Install Oni Blue (safe graphics)"
      linux: "/images/pxeboot/vmlinuz quiet rhgb splash root=live:CDLABEL=$LABEL rd.live.image enforcing=0 nomodeset"
      initrd: "/images/pxeboot/initrd.img"
YAML
done

# --- Live session: auto-login to Hyprland, installer on screen ----------------------
# No GDM: tty1 logs liveuser in and starts Hyprland (getty@tty1 drop-in, profile.d)
# (Fedora runs kmscon on tty1, which keeps getty off it; other consoles stay kmscon)
systemctl disable gdm.service
systemctl mask kmsconvt@tty1.service
systemctl enable getty@tty1.service
# liveuser is made at boot (oni-live-setup.service); passwordless admin, live only
echo 'liveuser ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/oni-live
chmod 440 /etc/sudoers.d/oni-live
systemctl enable oni-live-setup.service
systemctl --global enable oni-installer.service

# Nothing installs, updates or downloads in the live session
for u in brew-setup.service oni-flatpak-install.service flatpak-add-fedora-repos.service \
         bootloader-update.service rpm-ostreed-automatic.timer rpm-ostree-countme.timer \
         brew-update.timer brew-upgrade.timer oni-flatpak-update.timer oni-disk-guard.timer \
         fedora-atomic-desktop-mandb-update.service; do
  systemctl disable "$u" 2>/dev/null || true
  systemctl mask "$u" 2>/dev/null || true
done
for u in oni-helium-setup.service oni-claude-desktop-update.timer oni-housekeeping.timer \
         oni-disk-watch.timer grub-boot-success.timer oni-ups-check.service; do
  systemctl --global disable "$u" 2>/dev/null || true
  systemctl --global mask "$u" 2>/dev/null || true
done

# Read early at boot by oni-live-preload.service: what Hyprland, DMS and the installer
# load first (programs, their libraries, QML, fonts)
{
  for b in /usr/bin/Hyprland /usr/bin/quickshell /usr/bin/dms; do
    readlink -f "$b"; { ldd "$b" 2>/dev/null || true; } | awk '$3 ~ /^\// {print $3}' | xargs -r readlink -f
  done
  find /usr/lib64/qt6/qml /usr/lib64/qt6/plugins /usr/share/quickshell/dms /usr/share/oni-blue/installer \
       /usr/share/fonts/rsms-inter-fonts /usr/share/plymouth/themes/oni-blue -type f
} | sort -u > /usr/share/oni-blue/installer/preload.list
systemctl enable oni-live-preload.service

# The OS image this USB installs (image-builder copies it into containers-storage)
echo "ghcr.io/onitsoga-labs/oni-blue-dx:stable" > /usr/share/oni-blue/installer/payload

# Checks
test -x /usr/libexec/oni-blue/oni-install
if systemctl -q is-enabled gdm.service; then echo 'gdm is still on'; exit 1; fi   # tty1 logs in, not GDM
systemctl -q is-enabled getty@tty1.service
test "$(systemctl is-enabled kmsconvt@tty1.service)" = masked
command -v mksquashfs xorrisofs implantisomd5 >/dev/null   # ISO tools for image-builder
test -s /usr/share/oni-blue/installer/shell.qml
test "$(wc -l < /usr/share/oni-blue/installer/preload.list)" -gt 500
systemctl -q is-enabled oni-live-preload.service
grep -q retain-splash /usr/lib/systemd/system/plymouth-quit.service.d/oni-live.conf
ls /usr/lib/dracut/modules.d | grep -q dmsquash-live
ls /boot/efi/EFI/*/shim*.efi
