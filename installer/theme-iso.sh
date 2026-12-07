#!/bin/bash
# Give the installer ISO's boot menu the Oni Blue look (the theme from
# build_files/render-grub-theme.py, in /usr/share/oni-blue/grub of the image).
# scripts/make-iso.sh runs this after image-builder, inside the installer image,
# which has xorriso, mtools and isomd5sum. Usage: theme-iso.sh <iso>
#
# GRUB on a USB stick reads EFI/BOOT/grub.cfg from the small EFI partition appended
# to the ISO, so that copy is patched too (the ISO's own copy and the BIOS one as
# well). The theme lives in the ISO at /EFI/BOOT/oni-blue and loads once GRUB has
# found the stick by its label. The ARM ISO comes without that partition (only the
# EFI boot image in the ISO): this adds it, so the ARM ISO starts from a stick as well.
set -euo pipefail
iso="$1"
theme=/usr/share/oni-blue/grub
w="$(dirname "$iso")/.theme-work"
rm -rf "$w"; mkdir -p "$w"
test -f "$theme/theme.cfg"

# The appended EFI partition: its type and where it sits (512-byte blocks). The type is
# passed back to xorriso as it reports it (ef, 0xef or a GPT type GUID).
xorriso -indev "$iso" -report_system_area as_mkisofs > "$w/area.txt" 2>/dev/null || true
read -r ptype pstart pend < <(sed -n 's/^-append_partition 2 \([^ ]*\) --interval:local_fs:\([0-9]*\)d-\([0-9]*\)d::.*/\1 \2 \3/p' "$w/area.txt") || true
efi_file=()
if [ -n "${pend:-}" ]; then
    dd if="$iso" of="$w/esp.img" bs=512 skip="$pstart" count=$((pend - pstart + 1)) status=none
elif grep -qx -- "-e '/images/efiboot.img'" "$w/area.txt"; then
    # The ARM ISO has no EFI partition, only the EFI boot image as a file in the ISO
    # (El Torito), which starts a CD but not a USB stick. Theme that file, and append a
    # copy as partition 2, as on the x86 ISO, so the stick starts too.
    xorriso -osirrox on -indev "$iso" -extract /images/efiboot.img "$w/esp.img" > "$w/extract.log" 2>&1 \
        || { cat "$w/extract.log" >&2; exit 1; }
    chmod u+w "$w/esp.img"
    ptype=0xef efi_file=(-map "$w/esp.img" /images/efiboot.img)
    echo "theme-iso: EFI boot image only (ARM), appending it as the stick's EFI partition"
else
    echo "theme-iso: no EFI partition or EFI boot image found. xorriso reports:" >&2; cat "$w/area.txt" >&2; exit 1
fi

# The EFI menu, and the BIOS one where the ISO has BIOS boot (x86; ARM ISOs have none)
cfgs=("$w/efi.cfg") maps=(-map "$w/efi.cfg" /EFI/BOOT/grub.cfg)
xorriso -osirrox on -indev "$iso" -extract /EFI/BOOT/grub.cfg "$w/efi.cfg" > "$w/extract.log" 2>&1 \
    || { cat "$w/extract.log" >&2; exit 1; }
if xorriso -osirrox on -indev "$iso" -extract /boot/grub2/grub.cfg "$w/bios.cfg" > "$w/extract.log" 2>&1; then
    cfgs+=("$w/bios.cfg") maps+=(-map "$w/bios.cfg" /boot/grub2/grub.cfg)
else
    echo "theme-iso: no BIOS boot menu in this ISO, the EFI one only"
fi
chmod u+w "${cfgs[@]}"
# The look, a note while the stick is read, and the entries' names as pictures.
# Safe to run twice: the old block and calls are taken out first.
python3 - "${cfgs[@]}" <<'PY'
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
    for name, cls in (("Install ONI BLUE", "oni-install"), ("Install ONI BLUE (safe graphics)", "oni-safe")):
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
    "${maps[@]}" "${efi_file[@]}" -map "$theme" /EFI/BOOT/oni-blue > "$w/xorriso.log" 2>&1 || { cat "$w/xorriso.log" >&2; exit 1; }
implantisomd5 --force "$w/new.iso" >/dev/null
mv "$w/new.iso" "$iso"
rm -rf "$w"
echo "theme-iso: boot menu themed"
