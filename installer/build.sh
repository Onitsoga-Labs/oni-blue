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

# The live session reads the installer early too (oni-preload.service, from the OS
# image, reads this list while the splash plays)
find /usr/share/oni-blue/installer -type f >> /usr/share/oni-blue/preload.list
sort -u -o /usr/share/oni-blue/preload.list /usr/share/oni-blue/preload.list

# --- Wallpapers screen: a list with thumbnails --------------------------------------
# Oni Blue's own set comes from the OS image. The inspired set is on the installer only
# (files/usr/share/oni-blue/wallpapers/inspired), so updates never download it. Each
# picture gets a thumbnail, a style (from its name) and a look: dark or light, by how
# bright it is. finish copies dark ones to Pictures/Wallpapers/Dark and light ones to
# Light; DMS rotates through the folder of the current mode.
python3 - <<'PY'
import json, os, glob
from PIL import Image, ImageStat
W = "/usr/share/oni-blue/wallpapers"
os.makedirs(W + "/thumbs", exist_ok=True)
STYLES = {"anime": "Anime", "cinematic": "Cinematic", "cosmic": "Cosmic", "painterly": "Painterly",
          "photo": "Photo", "pixel-oni": "Pixel Oni", "pixel-vivid": "Pixel Vivid"}
LIGHT = 0.30   # average brightness (0 black, 1 white) from which a picture counts as light

def entry(path, style, tone=None):
    name = os.path.basename(path)
    with Image.open(path) as im:
        im = im.convert("RGB")
        if tone is None:
            bright = ImageStat.Stat(im.resize((96, 60)).convert("L")).mean[0] / 255
            tone = "light" if bright >= LIGHT else "dark"
        im.thumbnail((320, 200))
        thumb = f"{W}/thumbs/{os.path.splitext(name)[0]}.jpg"
        im.save(thumb, quality=82)
    return {"id": name, "file": path, "thumb": thumb, "style": style, "tone": tone,
            "bytes": os.path.getsize(path)}

out = []
own = "/usr/share/backgrounds/oni-blue"
for dark in sorted(glob.glob(own + "/dark/*.png")):
    out.append(entry(dark, "Oni Blue", "dark"))
    light = own + "/light/" + os.path.basename(dark).replace("-dark.", "-light.")
    if os.path.isfile(light):
        out.append(entry(light, "Oni Blue", "light"))
order = list(STYLES.values())
inspired = []
for path in sorted(glob.glob(W + "/inspired/*")):
    name = os.path.basename(path)
    two, one = "-".join(name.split("-")[:2]), name.split("-")[0]
    style = STYLES.get(two) or STYLES.get(one) or one.capitalize()
    inspired.append(entry(path, style))
inspired.sort(key=lambda e: (order.index(e["style"]) if e["style"] in order else len(order), e["style"], e["id"]))
out += inspired
with open(W + "/index.json", "w") as f:
    json.dump(out, f, indent=1)
print(len(out), "wallpapers:", sum(e["tone"] == "dark" for e in out), "dark,", sum(e["tone"] == "light" for e in out), "light")
PY
jq -e 'length >= 14 and all(.[]; (.thumb | test("^/")) and .bytes > 0)' /usr/share/oni-blue/wallpapers/index.json >/dev/null
for t in $(jq -r '.[].thumb' /usr/share/oni-blue/wallpapers/index.json); do test -s "$t"; done

# The OS image this USB installs (image-builder copies it into containers-storage)
echo "ghcr.io/onitsoga-labs/oni-blue-dx:stable" > /usr/share/oni-blue/installer/payload

# Checks
test -x /usr/libexec/oni-blue/oni-install
if systemctl -q is-enabled gdm.service; then echo 'gdm is still on'; exit 1; fi   # tty1 logs in, not GDM
systemctl -q is-enabled getty@tty1.service
test "$(systemctl is-enabled kmsconvt@tty1.service)" = masked
command -v mksquashfs xorrisofs implantisomd5 >/dev/null   # ISO tools for image-builder
test -s /usr/share/oni-blue/installer/shell.qml
grep -q /usr/share/oni-blue/installer/shell.qml /usr/share/oni-blue/preload.list
systemctl -q is-enabled oni-preload.service
grep -q retain-splash /usr/lib/systemd/system/plymouth-quit.service.d/oni-live.conf
ls /usr/lib/dracut/modules.d | grep -q dmsquash-live
ls /boot/efi/EFI/*/shim*.efi
