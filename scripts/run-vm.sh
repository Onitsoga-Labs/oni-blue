#!/usr/bin/env bash
# Boot the test disk in QEMU/KVM with UEFI. Login: oni / oni
set -euo pipefail
cd "$(dirname "$0")/.."
OVMF="$(nix build nixpkgs#OVMF.fd --no-link --print-out-paths | head -1)/FV/OVMF.fd"
exec qemu-system-x86_64 -enable-kvm -cpu host -smp 6 -m 8G \
  -bios "$OVMF" \
  -drive file=output/qcow2/disk.qcow2,if=virtio \
  -device virtio-vga-gl -display gtk,gl=on \
  -nic user,model=virtio-net-pci
