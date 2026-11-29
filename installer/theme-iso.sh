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
for cfg in "$w/efi.cfg" "$w/bios.cfg"; do
    grep -q "^search .* -l 'Oni-Blue-Installer'" "$cfg"
    sed -i "/^# Oni Blue: the menu's look/,/^fi\$/d" "$cfg"   # safe to run twice
    sed -i "/^search .* -l 'Oni-Blue-Installer'/a\\
\\
# Oni Blue: the menu's look (installer/theme-iso.sh)\\
set oni_theme=(\$root)/EFI/BOOT/oni-blue\\
set oni_theme_txt=theme-usb.txt\\
if [ -f \$oni_theme/theme.cfg ]; then\\
  source \$oni_theme/theme.cfg\\
fi" "$cfg"
    grep -q 'source $oni_theme/theme.cfg' "$cfg"
    # The entries' names are pictures in the theme (icons/<class>.png)
    sed -i -e "s/^menuentry 'Install Oni Blue' --class fedora /menuentry 'Install Oni Blue' --class oni-install --class fedora /" \
           -e "s/^menuentry 'Install Oni Blue (safe graphics)' --class fedora /menuentry 'Install Oni Blue (safe graphics)' --class oni-safe --class fedora /" "$cfg"
    grep -q -- '--class oni-install' "$cfg" && grep -q -- '--class oni-safe' "$cfg"
done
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
