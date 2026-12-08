#!/bin/bash
# Test VM only (account oni/oni). 3D printing and maker boards (owner, 2026-12-08):
# - AppImages run as you, mounted with FUSE: an old-style one (AppImageKit's runtime: it
#   loads libfuse.so.2 and mounts through fusermount, and says "AppImages require FUSE to
#   run" without them) and a new-style one (the static runtime: fusermount3 or fusermount).
#   Slicers ship both kinds.
# - A USB serial port (a 3D printer's or a board's) opens for the person at the desk, with no
#   dialout group (70-oni-blue-serial.rules tags it uaccess).
# Run by scripts/vm-checks/run.sh maker. Needs in output/vmshare/appimages:
# appimagetool-old.AppImage (AppImageKit release 13, obsolete-appimagetool-x86_64.AppImage)
# and appimagetool-new.AppImage (AppImage/appimagetool, continuous). For the serial part,
# plug a USB serial adapter (QEMU's FTDI one, /dev/ttyUSB0) into the VM first, from this
# PC. It needs a back end that counts as open: with "null" it never attaches.
#   printf 'chardev-add ringbuf,id=ser1,size=4096\ndevice_add usb-serial,chardev=ser1,id=serdev1\n' |
#     socat - unix-connect:output/monitor.sock
# Writes /mnt/oniout/check-maker.txt.
O=/mnt/oniout
exec > $O/check-maker.txt 2>&1
R=/run/user/1000; H=/var/home/oni
as() { sudo -u oni XDG_RUNTIME_DIR=$R HOME=$H PATH=/usr/local/bin:/usr/bin:/bin "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
note() { echo "      $*"; }

echo "== versions"; rpm -q fuse fuse-libs fuse3 2>&1; date

echo; echo "== 1. FUSE"
note "$(ls -l /usr/bin/fusermount /usr/bin/fusermount3 2>&1 | tr '\n' ' ')"
ok "fusermount (FUSE 2) is there, setuid root" "[ -u /usr/bin/fusermount ] && [ \"\$(stat -c %U /usr/bin/fusermount)\" = root ]"
ok "fusermount3 is setuid root" "[ -u /usr/bin/fusermount3 ]"
ok "the FUSE 2 library (libfuse.so.2)" "ldconfig -p | grep -q 'libfuse.so.2 '"
ok "/dev/fuse is open to every account" "[ \"\$(stat -c %a /dev/fuse)\" = 666 ]"

echo; echo "== 2. AppImages, as oni"
T=$(as mktemp -d)
for k in old new; do
    as cp $O/appimages/appimagetool-$k.AppImage $T/ && as chmod 755 $T/appimagetool-$k.AppImage
    out=$(cd $T && as timeout 60 ./appimagetool-$k.AppImage --version 2>&1); rc=$?
    note "$k: exit $rc: $(echo "$out" | tail -3 | tr '\n' ' ' | cut -c1-200)"
    ok "$k-style AppImage runs" "[ $rc = 0 ] && ! echo \"\$out\" | grep -q -i -E 'require FUSE|cannot mount|fusermount'"
    # Mounted, not unpacked: --appimage-mount keeps it mounted until it's stopped
    (cd $T && as timeout 15 ./appimagetool-$k.AppImage --appimage-mount >/tmp/aimount-$k.txt 2>&1) &
    sleep 4
    note "$k mounted at: $(head -1 /tmp/aimount-$k.txt)"
    mp=$(head -1 /tmp/aimount-$k.txt)
    note "$(grep -F " $mp " /proc/mounts | cut -c1-160)"
    ok "$k-style AppImage is mounted with FUSE as oni" "awk -v m=\"\$mp\" '\$2 == m && \$3 ~ /^fuse/ && /user_id=1000/' /proc/mounts | grep -q ."
    wait
    ok "... and unmounted after" "! grep -q -F \" \$mp \" /proc/mounts"
done
rm -rf "$T"

echo; echo "== 3. USB serial port (no dialout group)"
dev=$(ls /dev/ttyUSB* /dev/ttyACM* 2>/dev/null | head -1)
note "port: ${dev:-none}; oni's groups: $(id -nG oni)"
if [ -n "$dev" ]; then
    note "$(getfacl -p "$dev" 2>/dev/null | grep -v '^#' | tr '\n' ' ')"
    ok "udev tagged it uaccess" "udevadm info \"$dev\" | grep -q '^E: TAGS=.*:uaccess:'"
    ok "the person at the desk has it (ACL for oni)" "getfacl -p \"$dev\" | grep -q '^user:oni:rw'"
    ok "oni isn't in dialout" "! id -nG oni | grep -qw dialout"
    ok "oni opens it" "as python3 -c 'import os,sys; os.close(os.open(sys.argv[1], os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK))' \"$dev\""
else
    echo "FAIL  no USB serial port: plug one in through the QEMU monitor (see the top of this file)"; F=$((F+1))
fi

echo "passed $P, failed $F"
