#!/usr/bin/env bash
# Boot the test disk in QEMU/KVM with UEFI. Login: oni / oni
# Debug helpers (for troubleshooting a hung boot):
#   output/serial.log   the boot log (kernel + systemd), written live
#   output/serial.sock  a text login console into the VM: socat -,raw,echo=0 unix-connect:output/serial.sock
#   output/monitor.sock QEMU monitor, e.g. take a screenshot of the VM screen:
#     echo "screendump output/screen.ppm" | socat - unix-connect:output/monitor.sock
set -euo pipefail
cd "$(dirname "$0")/.."
ARCH="$(uname -m)"   # the VM matches this PC: x86_64 or aarch64 (ARM)

# UEFI firmware: from nixpkgs on NixOS, from Fedora's edk2 packages on Oni Blue / Fedora.
CODE="" VARS=""
pick() { # pick <dir> <code file> <vars file> ...
  local d=$1; shift
  while [[ $# -ge 2 ]]; do
    if [[ -z "$CODE" && -f "$d/$1" && -f "$d/$2" ]]; then CODE="$d/$1"; VARS="$d/$2"; fi
    shift 2
  done
}
if command -v nix >/dev/null 2>&1; then
  FV="$(nix build nixpkgs#OVMF.fd --no-link --print-out-paths | head -1)/FV"
  pick "$FV" OVMF_CODE.fd OVMF_VARS.fd AAVMF_CODE.fd AAVMF_VARS.fd QEMU_EFI.fd QEMU_VARS.fd
elif [[ "$ARCH" == aarch64 ]]; then
  pick /usr/share/edk2/aarch64 QEMU_EFI-pflash.raw vars-template-pflash.raw
  pick /usr/share/AAVMF AAVMF_CODE.fd AAVMF_VARS.fd
else
  for d in /usr/share/edk2/ovmf /usr/share/OVMF /usr/share/edk2/x64; do
    pick "$d" OVMF_CODE.fd OVMF_VARS.fd OVMF_CODE_4M.fd OVMF_VARS_4M.fd
  done
fi
[[ -n "$CODE" ]] || { echo "No UEFI firmware found. Install edk2-ovmf (x86) or edk2-aarch64 (ARM)." >&2; exit 1; }
# The VM writes its boot settings to its own copy of the variables file.
[[ -f "output/VARS-$ARCH.fd" ]] || { cp "$VARS" "output/VARS-$ARCH.fd"; chmod u+w "output/VARS-$ARCH.fd"; }
FIRMWARE=(-drive "if=pflash,format=raw,readonly=on,file=$CODE"
          -drive "if=pflash,format=raw,file=output/VARS-$ARCH.fd")

if [[ "$ARCH" == aarch64 ]]; then
  # ARM's "virt" machine has no VGA and no PS/2: use virtio-gpu and USB input
  QEMU=(qemu-system-aarch64 -machine virt -enable-kvm -cpu host)
  DISPLAY_DEV=(-device virtio-gpu-gl-pci -device qemu-xhci -device usb-kbd -device usb-tablet)
else
  QEMU=(qemu-system-x86_64 -enable-kvm -cpu host)
  DISPLAY_DEV=(-device virtio-vga-gl)
fi
rm -f output/monitor.sock output/serial.sock

mkdir -p output/vmshare   # shared folder: scripts/vm-check.sh gets screenshots back through it
exec "${QEMU[@]}" -smp 6 -m 8G \
  "${FIRMWARE[@]}" \
  -drive file=output/qcow2/disk.qcow2,if=virtio \
  "${DISPLAY_DEV[@]}" -display gtk,gl=on \
  -nic user,model=virtio-net-pci \
  -virtfs local,path=output/vmshare,mount_tag=oniout,security_model=none \
  -chardev socket,id=con0,path=output/serial.sock,server=on,wait=off,logfile=output/serial.log \
  -serial chardev:con0 \
  -monitor unix:output/monitor.sock,server,nowait
