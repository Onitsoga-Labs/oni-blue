#!/usr/bin/env bash
# Boot the test disk in QEMU/KVM with UEFI. Login: oni / oni
# Debug helpers (for troubleshooting a hung boot):
#   output/serial.log   the boot log (kernel + systemd), written live
#   output/serial.sock  a text login console into the VM: socat -,raw,echo=0 unix-connect:output/serial.sock
#   output/monitor.sock QEMU monitor, e.g. take a screenshot of the VM screen:
#     echo "screendump output/screen.ppm" | socat - unix-connect:output/monitor.sock
set -euo pipefail
cd "$(dirname "$0")/.."
OVMF="$(nix build nixpkgs#OVMF.fd --no-link --print-out-paths | head -1)/FV/OVMF.fd"
rm -f output/monitor.sock output/serial.sock
exec qemu-system-x86_64 -enable-kvm -cpu host -smp 6 -m 8G \
  -bios "$OVMF" \
  -drive file=output/qcow2/disk.qcow2,if=virtio \
  -device virtio-vga-gl -display gtk,gl=on \
  -nic user,model=virtio-net-pci \
  -chardev socket,id=con0,path=output/serial.sock,server=on,wait=off,logfile=output/serial.log \
  -serial chardev:con0 \
  -monitor unix:output/monitor.sock,server,nowait
