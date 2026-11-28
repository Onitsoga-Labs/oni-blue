#!/usr/bin/env bash
# Boot the test disk in QEMU/KVM with UEFI. Login: oni / oni
# Debug helpers (for troubleshooting a hung boot):
#   output/serial.log   the boot log (kernel + systemd), written live
#   output/serial.sock  a text login console into the VM: socat -,raw,echo=0 unix-connect:output/serial.sock
#   output/monitor.sock QEMU monitor, e.g. take a screenshot of the VM screen:
#     echo "screendump output/screen.ppm" | socat - unix-connect:output/monitor.sock
set -euo pipefail
cd "$(dirname "$0")/.."
# UEFI firmware: from nixpkgs on NixOS, from the edk2-ovmf package on Oni Blue / Fedora.
if command -v nix >/dev/null 2>&1; then
  FIRMWARE=(-bios "$(nix build nixpkgs#OVMF.fd --no-link --print-out-paths | head -1)/FV/OVMF.fd")
else
  CODE="" VARS=""
  for d in /usr/share/edk2/ovmf /usr/share/OVMF /usr/share/edk2/x64; do
    for c in OVMF_CODE.fd OVMF_CODE_4M.fd; do
      if [[ -z "$CODE" && -f "$d/$c" ]]; then CODE="$d/$c"; VARS="$d/${c/CODE/VARS}"; fi
    done
  done
  [[ -n "$CODE" && -f "$VARS" ]] || { echo "No UEFI firmware found. Install edk2-ovmf." >&2; exit 1; }
  # The VM writes its boot settings to its own copy of the variables file.
  [[ -f output/OVMF_VARS.fd ]] || cp "$VARS" output/OVMF_VARS.fd
  FIRMWARE=(-drive "if=pflash,format=raw,readonly=on,file=$CODE"
            -drive "if=pflash,format=raw,file=output/OVMF_VARS.fd")
fi
rm -f output/monitor.sock output/serial.sock
exec qemu-system-x86_64 -enable-kvm -cpu host -smp 6 -m 8G \
  "${FIRMWARE[@]}" \
  -drive file=output/qcow2/disk.qcow2,if=virtio \
  -device virtio-vga-gl -display gtk,gl=on \
  -nic user,model=virtio-net-pci \
  -chardev socket,id=con0,path=output/serial.sock,server=on,wait=off,logfile=output/serial.log \
  -serial chardev:con0 \
  -monitor unix:output/monitor.sock,server,nowait
