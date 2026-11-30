#!/bin/bash
# Give the installer ISO's boot menu the Oni Blue look (the theme from
# build_files/render-grub-theme.py, in /usr/share/oni-blue/grub of the image).
# scripts/make-iso.sh runs this after image-builder, inside the installer image,
# which has xorriso, mtools and isomd5sum. Usage: theme-iso.sh <iso>
#
# GRUB on a USB stick reads EFI/BOOT/grub.cfg from the small EFI partition appended
# to the ISO, so that copy is patched too (the ISO's own copy and the BIOS one as
# well). The theme lives in the ISO at /EFI/BOOT/oni-blue and loads once GRUB has
# found the stick by its label.
set -euo pipefail
iso="$1"
theme=/usr/share/oni-blue/grub
w="$(dirname "$iso")/.theme-work"
rm -rf "$w"; mkdir -p "$w"
test -f "$theme/theme.cfg"

# The appended EFI partition: its type and where it sits (512-byte blocks)
read -r ptype pstart pend < <(xorriso -indev "$iso" -report_system_area as_mkisofs 2>/dev/null |
    sed -n 's/^-append_partition 2 \([0-9a-fA-F]*\) --interval:local_fs:\([0-9]*\)d-\([0-9]*\)d::.*/\1 \2 \3/p')
[ -n "${pend:-}" ] || { echo "theme-iso: no appended EFI partition found" >&2; exit 1; }
dd if="$iso" of="$w/esp.img" bs=512 skip="$pstart" count=$((pend - pstart + 1)) status=none

xorriso -osirrox on -indev "$iso" -extract /EFI/BOOT/grub.cfg "$w/efi.cfg" \
    -extract /boot/grub2/grub.cfg "$w/bios.cfg" 2>/dev/null
chmod u+w "$w"/*.cfg
# The look, a note while the stick is read, and the entries' names as pictures.
# Safe to run twice: the old block and calls are taken out first.
python3 - "$w/efi.cfg" "$w/bios.cfg" <<'PY'
import re, sys
BLOCK = """
# Oni Blue: the menu's look (installer/theme-iso.sh)
set oni_theme=($root)/EFI/BOOT/oni-blue
export oni_theme
set oni_theme_txt=theme-usb.txt
if [ -f $oni_theme/theme.cfg ]; then
  source $oni_theme/theme.cfg
fi
# Oni Blue: end of the look
"""
# Each entry first says what's happening: GRUB then reads the system from the stick (up
# to a minute on a slow one) and shows only its text window (starting.cfg, from the theme)
CALL = "\tif [ -f $oni_theme/starting.cfg ]; then source $oni_theme/starting.cfg; fi\n"
for path in sys.argv[1:]:
    c = open(path).read()
    assert re.search(r"^search .* -l 'Oni-Blue-Installer'$", c, re.M), path
    # Take out an earlier run: this block, or the older one that ended at "fi"
    c = re.sub(r"\n# Oni Blue: the menu's look.*?\n# Oni Blue: end of the look\n", "\n", c, flags=re.S)
    c = re.sub(r"\n# Oni Blue: the menu's look.*?\nfi\n", "\n", c, flags=re.S)
    c = re.sub(r"^\t(oni_starting|if \[ -f \$oni_theme/starting\.cfg \].*)\n", "", c, flags=re.M)
    c = re.sub(r"(^search .* -l 'Oni-Blue-Installer'\n)", lambda m: m.group(1) + BLOCK, c, count=1, flags=re.M)
    for name, cls in (("Install Oni Blue", "oni-install"), ("Install Oni Blue (safe graphics)", "oni-safe")):
        head = re.escape(f"menuentry '{name}' ") + r"(--class " + cls + r" )?--class fedora (.*)\{\n"
        c, n = re.subn("^" + head, lambda m: f"menuentry '{name}' --class {cls} --class fedora {m.group(2)}{{\n{CALL}", c, flags=re.M)
        assert n == 1, (path, name, n)
    assert c.count(CALL) == 2 and "source $oni_theme/theme.cfg" in c
    open(path, "w").write(c)
PY
mcopy -o -i "$w/esp.img" "$w/efi.cfg" ::/EFI/BOOT/grub.cfg

# A new ISO with the same boot setup (replay), the patched EFI partition and the theme
xorriso -indev "$iso" -outdev "$w/new.iso" -boot_image any replay \
    -append_partition 2 "$ptype" "$w/esp.img" \
    -map "$w/efi.cfg" /EFI/BOOT/grub.cfg -map "$w/bios.cfg" /boot/grub2/grub.cfg \
    -map "$theme" /EFI/BOOT/oni-blue > "$w/xorriso.log" 2>&1 || { cat "$w/xorriso.log" >&2; exit 1; }
implantisomd5 --force "$w/new.iso" >/dev/null
mv "$w/new.iso" "$iso"
rm -rf "$w"
echo "theme-iso: boot menu themed"
