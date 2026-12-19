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
# The Internet screen's Wi-Fi QR scan: zbar's GStreamer element (oni-qr-scan)
dnf5 -y install gstreamer1-plugins-bad-free-zbar
# GRUB reads this whole file from the stick before anything else shows (a minute at
# 5 MB/s when it was 264 MB). Graphics drivers and their firmware (NVIDIA's alone was
# 107 MB) load from the live system right after; until then the splash uses the
# firmware's screen (simpledrm). Starting from a stick needs no network either.
cat > /usr/lib/dracut/dracut.conf.d/40-oni-live.conf <<'CONF'
compress="zstd"
add_dracutmodules+=" dmsquash-live "
omit_drivers+=" nouveau amdgpu radeon "
omit_dracutmodules+=" network network-manager ifcfg nfs iscsi nbd fcoe fcoe-uefi nvmf cifs "
CONF
KVER="$(ls /usr/lib/modules | head -1)"
DRACUT_NO_XATTR=1 dracut --no-hostonly --reproducible --force --zstd --add "ostree dmsquash-live" \
    "/usr/lib/modules/$KVER/initramfs.img" "$KVER"
# Keep it small (see above): fail the build if it grows back past 160 MB
size=$(stat -c %s "/usr/lib/modules/$KVER/initramfs.img")
echo "live initramfs: $((size / 1048576)) MB"
[ "$size" -lt $((160 * 1048576)) ]
lsinitrd "/usr/lib/modules/$KVER/initramfs.img" > /tmp/initrd.list
# NVIDIA's graphics firmware stays out. ARM kernels also have drivers for NVIDIA's Tegra
# chips (USB controller, display engine) with small firmware in nvidia/tegra*: an ARM
# board may need those to start from the stick, so they may stay. Through a file, not a
# pipe: with pipefail, grep -q ending a pipe early reads as a failure.
grep 'usr/lib/firmware/nvidia/' /tmp/initrd.list | grep -v 'usr/lib/firmware/nvidia/tegra' > /tmp/nvidia.list || true
if [ -s /tmp/nvidia.list ]; then
    echo "FAIL: NVIDIA graphics firmware in the live initramfs:" >&2; cat /tmp/nvidia.list >&2; exit 1
fi
grep -q 'usr/lib/dracut/hooks\|dmsquash-live' /tmp/initrd.list
rm -f /tmp/initrd.list /tmp/nvidia.list
# shim + GRUB for the ISO (image-builder reads them from /boot/efi)
mkdir -p /boot/efi; cp -ra /usr/lib/efi/*/*/EFI /boot/efi

# --- ISO layout: label and boot menu -------------------------------------------------
LABEL=Oni-Blue-Installer
for d in /usr/lib/bootc-image-builder /usr/lib/image-builder/bootc; do
  mkdir -p "$d"
  cat > "$d/iso.yaml" <<YAML
label: "$LABEL"
grub2:
  timeout: 3
  entries:
    - name: "Install ONI BLUE"
      linux: "/images/pxeboot/vmlinuz quiet rhgb splash root=live:CDLABEL=$LABEL rd.live.image enforcing=0"
      initrd: "/images/pxeboot/initrd.img"
    - name: "Install ONI BLUE (safe graphics)"
      linux: "/images/pxeboot/vmlinuz quiet rhgb splash root=live:CDLABEL=$LABEL rd.live.image enforcing=0 nomodeset"
      initrd: "/images/pxeboot/initrd.img"
YAML
done

# --- Live session: auto-login to Hyprland, installer on screen ----------------------
# No login screen: tty1 logs liveuser in and starts Hyprland (getty@tty1 drop-in,
# profile.d). greetd would take tty1 (it conflicts with getty@tty1), so it stays off.
# (Fedora runs kmscon on tty1, which keeps getty off it; other consoles stay kmscon)
systemctl disable greetd.service oni-greeter-keyboard.service
systemctl mask kmsconvt@tty1.service
systemctl enable getty@tty1.service
# liveuser is made at boot (oni-live-setup.service); passwordless admin, live only
echo 'liveuser ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/oni-live
chmod 440 /etc/sudoers.d/oni-live
systemctl enable oni-live-setup.service
systemctl --global enable oni-installer.service
# Keep the live session light (owner, 2026-11-29): the installer covers the whole screen,
# so DMS and the start-up screen don't start behind it. "Try Oni Blue first" starts them
# (disabled, not masked, so it can).
systemctl --global disable dms.service oni-startup-screen.service
# No thrash guard (oni-blue-mglru.conf) on the stick: the install copies the system through
# /tmp, which is RAM, and on a 4 GB machine a slow copy beats a kernel close that leaves a
# half-written disk. The installed system has it. docs/MAINTAINING.md -> Low memory.
ln -sf /dev/null /etc/tmpfiles.d/oni-blue-mglru.conf

# Nothing installs, updates or downloads in the live session
for u in brew-setup.service oni-flatpak-install.service flatpak-add-fedora-repos.service \
         bootloader-update.service rpm-ostreed-automatic.timer rpm-ostree-countme.timer \
         brew-update.timer brew-upgrade.timer oni-flatpak-update.timer oni-disk-guard.timer \
         fedora-atomic-desktop-mandb-update.service \
         oni-vendor-browsers.timer; do
  systemctl disable "$u" 2>/dev/null || true
  systemctl mask "$u" 2>/dev/null || true
done
for u in oni-browser-setup.service oni-thorium-update.timer oni-ai-apps-update.timer oni-housekeeping.timer \
         oni-disk-watch.timer grub-boot-success.timer oni-ups-check.service \
         oni-apps-status.service oni-apps-status.path; do
  systemctl --global disable "$u" 2>/dev/null || true
  systemctl --global mask "$u" 2>/dev/null || true
done

# The "Install Oni Blue" app's own icon (files/, copied before this script runs): the
# desktop file must name it, and the hicolor cache must know it, or the launcher shows none
test -s /usr/share/icons/hicolor/scalable/apps/oni-blue-install.svg
grep -qx 'Icon=oni-blue-install' /usr/share/applications/oni-install.desktop
if command -v gtk-update-icon-cache >/dev/null; then gtk-update-icon-cache -f -t /usr/share/icons/hicolor; fi

# Privacy in setup (owner, 2026-11-29): every screen with a PrivacyNote is listed on the
# Privacy screen (privacyElsewhere), so the person sees all of them in one place
python3 - <<'EOF'
import re, sys
s = open("/usr/share/oni-blue/installer/shell.qml", encoding="utf-8").read()
body = s[:s.index("\n    component ")]
marks = [(m.start(), int(m.group(1))) for m in re.finditer(r"^\s*// (\d+) — ", body, re.M)]
pe = s[s.index("readonly property var privacyElsewhere"):]
pe = pe[:pe.index("\n    }\n")]
listed = {int(m.group(1)) for m in re.finditer(r"page:[^,\n]*?(\d+)", pe)}
bad = [n for k, (pos, n) in enumerate(marks)
       if n != 8 and "PrivacyNote" in body[pos:(marks[k + 1][0] if k + 1 < len(marks) else len(body))] and n not in listed]
if bad:
    sys.exit(f"FAIL: screens {bad} have a PrivacyNote but aren't listed on the Privacy screen (privacyElsewhere)")
print(f"privacy in setup: screens {sorted(listed)} listed")
EOF

# The live session reads the installer early too (oni-preload.service, from the OS
# image, reads this list while the splash plays)
find /usr/share/oni-blue/installer -type f >> /usr/share/oni-blue/preload.list
sort -u -o /usr/share/oni-blue/preload.list /usr/share/oni-blue/preload.list

# --- Wallpapers screen: a list with thumbnails --------------------------------------
# Oni Blue's own set comes from the OS image. The inspired set is on the installer only
# (files/usr/share/oni-blue/wallpapers/inspired), so updates never download it. Each
# picture gets a thumbnail, a style (from its name) and a look: dark or light, by how
# bright it is, or any: colorful and neither very dark nor very light, so it suits both
# modes. finish copies dark ones to Pictures/Wallpapers/Dark, light ones to Light, and
# any ones to Any with a link in Dark and in Light; DMS rotates through the folder of
# the current mode, and its picker shows that folder, so each mode sees its own and Any.
# The owner's sorting wins over these guesses: wallpapers/groups.json (see
# docs/MAINTAINING.md -> Installer wallpapers).
python3 - <<'PY'
import json, os, glob, sys
from PIL import Image, ImageStat
W = "/usr/share/oni-blue/wallpapers"
os.makedirs(W + "/thumbs", exist_ok=True)
STYLES = {"anime": "Anime", "cinematic": "Cinematic", "cosmic": "Cosmic", "painterly": "Painterly",
          "photo": "Photo", "pixel-oni": "Pixel Oni", "pixel-vivid": "Pixel Vivid"}
LIGHT = 0.30   # average brightness (0 black, 1 white) from which a picture counts as light
# "any": colorfulness (Hasler and Suesstrunk; 59 "quite colorful", 82 "highly") from 65,
# with brightness between these. On the 2026-11 set that's the 15 vivid ones.
ANY_COLOR, ANY_BRIGHT = 65, (0.22, 0.58)

def colorful(im):
    # get_flattened_data replaces getdata (deprecated; gone in Pillow 14)
    px = list(getattr(im, "get_flattened_data", im.getdata)())
    rg = [r - g for r, g, _ in px]
    yb = [0.5 * (r + g) - b for r, g, b in px]
    def mean(v): return sum(v) / len(v)
    def sd(v):
        m = mean(v)
        return (sum((x - m) ** 2 for x in v) / len(v)) ** 0.5
    return (sd(rg) ** 2 + sd(yb) ** 2) ** 0.5 + 0.3 * (mean(rg) ** 2 + mean(yb) ** 2) ** 0.5

def entry(path, style, tone=None, always=False):
    name = os.path.basename(path)
    with Image.open(path) as im:
        im = im.convert("RGB")
        if tone is None:
            small = im.resize((96, 60))
            bright = ImageStat.Stat(small.convert("L")).mean[0] / 255
            if colorful(small) >= ANY_COLOR and ANY_BRIGHT[0] <= bright <= ANY_BRIGHT[1]:
                tone = "any"
            else:
                tone = "light" if bright >= LIGHT else "dark"
        im.thumbnail((320, 200))
        thumb = f"{W}/thumbs/{os.path.splitext(name)[0]}.jpg"
        im.save(thumb, quality=82)
    return {"id": name, "file": path, "thumb": thumb, "style": style, "tone": tone,
            "bytes": os.path.getsize(path), "always": always}

# Oni Blue's own set is "always": every install gets it, and the screen doesn't show it
# (owner, 2026-11-29), so leaving out every extra still leaves wallpapers.
out = []
own = "/usr/share/backgrounds/oni-blue"
for dark in sorted(glob.glob(own + "/dark/*.png")):
    out.append(entry(dark, "ONI BLUE", "dark", always=True))
    light = own + "/light/" + os.path.basename(dark).replace("-dark.", "-light.")
    if os.path.isfile(light):
        out.append(entry(light, "ONI BLUE", "light", always=True))
order = list(STYLES.values())
# groups.json: {"file.webp": {"tone": "dark" | "light" | "any", "style": "Name"}}, either key
# optional; keys starting with "_" are notes. A name that isn't in inspired/ fails the
# build, so a renamed or removed picture can't leave a stale line behind.
groups = {}
if os.path.isfile(W + "/groups.json"):
    with open(W + "/groups.json") as f:
        groups = {k: v for k, v in json.load(f).items() if not k.startswith("_")}
names = {os.path.basename(p) for p in glob.glob(W + "/inspired/*")}
if sorted(set(groups) - names):
    sys.exit(f"FAIL: groups.json names pictures that aren't in inspired/: {sorted(set(groups) - names)}")
bad = [k for k, v in groups.items() if v.get("tone") not in (None, "dark", "light", "any")
       or not isinstance(v.get("style", ""), str)]
if bad:
    sys.exit(f"FAIL: groups.json has a tone that isn't dark, light or any, or a bad style: {bad}")
inspired = []
for path in sorted(glob.glob(W + "/inspired/*")):
    name = os.path.basename(path)
    two, one = "-".join(name.split("-")[:2]), name.split("-")[0]
    style = STYLES.get(two) or STYLES.get(one) or one.capitalize()
    g = groups.get(name, {})
    inspired.append(entry(path, g.get("style") or style, g.get("tone")))
inspired.sort(key=lambda e: (order.index(e["style"]) if e["style"] in order else len(order), e["style"], e["id"]))
out += inspired
with open(W + "/index.json", "w") as f:
    json.dump(out, f, indent=1)
print(len(out), "wallpapers:", *[f'{sum(e["tone"] == t for e in out)} {t}' for t in ("dark", "light", "any")],
      f"({len(groups)} sorted by hand)")
PY
jq -e 'length >= 14 and all(.[]; (.thumb | test("^/")) and .bytes > 0)' /usr/share/oni-blue/wallpapers/index.json >/dev/null
jq -e '[.[] | select(.always)] | length >= 2 and any(.[]; .tone == "dark") and any(.[]; .tone == "light")' \
    /usr/share/oni-blue/wallpapers/index.json >/dev/null
for t in $(jq -r '.[].thumb' /usr/share/oni-blue/wallpapers/index.json); do test -s "$t"; done

# --- Apps on the stick ---------------------------------------------------------------
# The desktop apps first boot would download from Flathub (flatpaks.list), installed here
# into a Flatpak installation of their own. oni-install start copies it to the new
# system's /var/lib/flatpak while the person types, so the apps are there at first start,
# with no internet. They stay linked to Flathub, so they update as usual; the OS image
# never carries them.
BUNDLE=/usr/share/oni-blue/flatpak
mapfile -t APPS < <(sed 's/#.*//; s/[[:space:]]//g; /^$/d' /usr/share/oni-blue/flatpaks.list)
(
  export FLATPAK_SYSTEM_DIR="$BUNDLE"
  flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  flatpak install --system --noninteractive flathub "${APPS[@]}"
  for a in "${APPS[@]}"; do
    flatpak info --system "$a" >/dev/null || { echo "$a is missing from the stick's apps"; exit 1; }
  done
)
rm -rf "$BUNDLE/repo/tmp/"* "$BUNDLE/.changed" 2>/dev/null || true
echo "apps on the stick: ${#APPS[@]}, $(du -sh "$BUNDLE" | cut -f1)"

# The OS image this USB installs: installer/Containerfile's last step (PAYLOAD)

# Checks
test -x /usr/libexec/oni-blue/oni-install
/usr/libexec/oni-blue/oni-qr-scan selftest
gst-inspect-1.0 zbar >/dev/null; gst-inspect-1.0 pipewiresrc >/dev/null
if systemctl -q is-enabled greetd.service; then echo 'greetd is still on'; exit 1; fi   # tty1 logs in, not greetd
test ! -e /etc/systemd/system/display-manager.service
systemctl -q is-enabled getty@tty1.service
test ! -e /etc/systemd/user/graphical-session.target.wants/dms.service      # no DMS behind the installer
test ! -e /etc/systemd/user/graphical-session.target.wants/oni-startup-screen.service
test "$(systemctl is-enabled kmsconvt@tty1.service)" = masked
test -f /usr/lib/tmpfiles.d/oni-blue-mglru.conf; [ "$(readlink /etc/tmpfiles.d/oni-blue-mglru.conf)" = /dev/null ]   # thrash guard off on the stick
command -v mksquashfs xorrisofs implantisomd5 >/dev/null   # ISO tools for image-builder
test -s /usr/share/oni-blue/installer/shell.qml
test -s /usr/share/oni-blue/installer/OniI18n.qml          # the link to the OS image's i18n helper
test -s /usr/share/oni-blue/installer/translations/de.json # the wizard's words (ONI-165)
grep -q /usr/share/oni-blue/installer/shell.qml /usr/share/oni-blue/preload.list
systemctl -q is-enabled oni-preload.service
grep -q retain-splash /usr/lib/systemd/system/plymouth-quit.service.d/oni-live.conf
ls /usr/lib/dracut/modules.d | grep dmsquash-live >/dev/null
ls /boot/efi/EFI/*/shim*.efi
