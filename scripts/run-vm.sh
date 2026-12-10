#!/usr/bin/env bash
# Boot the test disk in QEMU/KVM with UEFI. Login: oni / oni
# --iso: boot output/iso/install.iso instead, with an empty disk to install to
#        (output/iso/target.qcow2, kept between runs; delete it to start over).
#        After the install, the same command boots the installed disk.
# Window: virt-viewer's SPICE window (remote-viewer) when it's installed, else QEMU's own.
#   Keys go to the VM while its window has focus, Super shortcuts too; Ctrl+Alt lets go.
#   "Send key" in the window's menu sends Ctrl+Alt+F3 and the like. Closing the window
#   turns the VM off.
# VM_GTK=1: QEMU's own window even when virt-viewer is installed.
# VM_RAM=4G: the VM's memory (default 8G); 4G is UTM's default on a Mac.
# VM_NOGL=1: plain display without GPU acceleration, so "screendump" works.
# VM_HEADLESS=1: no window on this PC (drive it through the monitor socket).
# VM_RES=2560x1600: the screen size the VM reports (default: QEMU's, 1280x800).
# VM_NONET=1: no network card, like a laptop with no Wi-Fi set up (offline paths).
# VM_ISO_MBPS=5: read the ISO at 5 MB/s, like a slow USB stick (to see what the boot
#   menu and splash show while the stick is read).
# VM_SOCKETS=<dir>: put the sockets and serial.log there instead of output/, so two
#   VMs (two sessions) never share a monitor socket.
# VM_AUTOINSTALL=scripts/autoinstall.example.json: test the installer with no typing.
#   Implies --iso, on a new empty target disk. The wizard takes its answers from that
#   file (passed as QEMU fw_cfg opt/oni-blue/autoinstall, which only a VM has), installs,
#   restarts into the new system, and gives it the serial login, so scripts/vm-exec.sh
#   works there. Test only: docs/MAINTAINING.md -> Installer ISO.
# VM_TPM=1: a TPM 2.0 chip (swtpm, from PATH or nixpkgs), for the password through the chip at
#   start-up. Its state stays in <sockets>/tpm between boots, like a real chip; delete
#   that folder with the target disk to start over.
# VM_SECUREBOOT=1: Secure Boot on, with Microsoft's keys, as on a PC from a shop (x86;
#   nixpkgs OVMFFull, or Fedora's OVMF_*.secboot.fd). Its own boot settings file
#   (VARS-<arch>-sb.fd next to the usual one): delete it to start over, keys unenrolled.
#   For the NVIDIA images' blue MokManager screen (docs/MAINTAINING.md -> Secure Boot).
# VM_ISO=<file>: boot that ISO instead of output/iso/install.iso (a downloaded one, say).
# VM_ARCH=aarch64: an ARM PC on this x86 PC, emulated without KVM, so many times slower.
#   For the ARM installer: VM_ARCH=aarch64 VM_ISO=<ARM ISO> scripts/run-vm.sh --iso. Its
#   empty disk is output/iso/target-aarch64.qcow2.
# Debug helpers (for troubleshooting a hung boot):
#   output/serial.log   the boot log (kernel + systemd), written live
#   output/serial.sock  a text login console into the VM: socat -,raw,echo=0 unix-connect:output/serial.sock
#   output/monitor.sock QEMU monitor, e.g. take a screenshot of the VM screen:
#     echo "screendump output/screen.ppm" | socat - unix-connect:output/monitor.sock
set -euo pipefail
[[ -f "${VM_AUTOINSTALL:-}" ]] && VM_AUTOINSTALL="$(realpath "$VM_AUTOINSTALL")"   # before the cd
ISO=output/iso/install.iso; [[ -n "${VM_ISO:-}" ]] && ISO="$(realpath -m "$VM_ISO")"
cd "$(dirname "$0")/.."
HOST_ARCH="$(uname -m)"
ARCH="${VM_ARCH:-$HOST_ARCH}"   # the VM matches this PC: x86_64 or aarch64 (ARM)
[[ "$ARCH" == "$HOST_ARCH" || ( "$ARCH" == aarch64 && "$HOST_ARCH" == x86_64 ) ]] \
  || { echo "VM_ARCH=aarch64 is the one choice, on an x86 PC" >&2; exit 1; }
DISK=output/qcow2/disk.qcow2 VARSFILE="output/VARS-$ARCH.fd" EXTRA=()
# QEMU processes from this checkout already using disk $1 (any sockets): a second VM on it
# would corrupt it, and a test install would delete it under the first
disk_users() {
  local here p; here="$(pwd -P)"
  ps -eo pid=,comm= | awk '$2 ~ /qemu-system/ {print $1}' | while read -r p; do
    [ "$(readlink "/proc/$p/cwd" 2>/dev/null)" = "$here" ] || continue
    tr '\0' '\n' < "/proc/$p/cmdline" 2>/dev/null | grep -Fx -- "file=$1,if=virtio" >/dev/null && echo "$p"
  done
  return 0
}
in_use() { [ -z "$(disk_users "$1")" ] || { echo "A VM is already running on $1 (scripts/vm-stop.sh stops it)." >&2; exit 1; }; }
if [[ -n "${VM_AUTOINSTALL:-}" ]]; then
  [[ -f "$VM_AUTOINSTALL" ]] || { echo "No answers file at $VM_AUTOINSTALL" >&2; exit 1; }
  ANSWERS="$(realpath "$VM_AUTOINSTALL")"
  [[ "$ANSWERS" != *,* ]] || { echo "The answers file's path can't have a comma (QEMU option)" >&2; exit 1; }
  set -- --iso
fi
if [[ "${1:-}" == --iso ]]; then
  [[ -f "$ISO" ]] || { echo "No ISO at $ISO. Run scripts/make-iso.sh first." >&2; exit 1; }
  [[ "$ISO" != *,* ]] || { echo "The ISO's path can't have a comma (QEMU option)" >&2; exit 1; }
  DISK=output/iso/target.qcow2 VARSFILE="output/iso/VARS-$ARCH.fd"
  [[ "$ARCH" == "$HOST_ARCH" ]] || DISK="output/iso/target-$ARCH.qcow2"
  in_use "$DISK"
  # A test install starts over: new empty disk, new boot settings
  [[ -n "${ANSWERS:-}" ]] && rm -f "$DISK" "$VARSFILE"
  mkdir -p output/iso   # not there yet when the ISO comes from VM_ISO
  [[ -f "$DISK" ]] || qemu-img create -q -f qcow2 "$DISK" 64G
  # The installer boots from the ISO until the disk has a system, then the disk wins
  THROTTLE=""; [[ -n "${VM_ISO_MBPS:-}" ]] && THROTTLE=",throttling.bps-read=$((VM_ISO_MBPS * 1000000))"
  EXTRA=(-drive "file=$ISO,media=cdrom,readonly=on$THROTTLE" -boot order=dc)
  [[ -n "${ANSWERS:-}" ]] && EXTRA+=(-fw_cfg "name=opt/oni-blue/autoinstall,file=$ANSWERS")
fi
in_use "$DISK"

# UEFI firmware: from nixpkgs on NixOS, from Fedora's edk2 packages on Oni Blue / Fedora.
CODE="" VARS=""
pick() { # pick <dir> <code file> <vars file> ...
  local d=$1; shift
  while [[ $# -ge 2 ]]; do
    if [[ -z "$CODE" && -f "$d/$1" && -f "$d/$2" ]]; then CODE="$d/$1"; VARS="$d/$2"; fi
    shift 2
  done
}
if [[ "$ARCH" != "$HOST_ARCH" ]]; then
  # Emulated ARM: the ARM firmware QEMU ships, or Fedora's edk2-aarch64
  pick "$(dirname "$(readlink -f "$(command -v qemu-system-aarch64)")")/../share/qemu" edk2-aarch64-code.fd edk2-arm-vars.fd
  pick /usr/share/edk2/aarch64 QEMU_EFI-pflash.raw vars-template-pflash.raw
elif command -v nix >/dev/null 2>&1; then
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
SB=()
if [[ -n "${VM_SECUREBOOT:-}" ]]; then
  [[ "$ARCH" == x86_64 ]] || { echo "VM_SECUREBOOT is for x86 only" >&2; exit 1; }
  CODE="" VARS=""
  if command -v nix >/dev/null 2>&1; then
    pick "$(nix build nixpkgs#OVMFFull.fd --no-link --print-out-paths | head -1)/FV" OVMF_CODE.ms.fd OVMF_VARS.ms.fd
  else
    pick /usr/share/edk2/ovmf OVMF_CODE.secboot.fd OVMF_VARS.secboot.fd
  fi
  [[ -n "$CODE" ]] || { echo "No Secure Boot firmware found (edk2-ovmf's OVMF_CODE.secboot.fd)." >&2; exit 1; }
  VARSFILE="${VARSFILE%.fd}-sb.fd"
  # A test install starts over here too, or the last run's enrolled key hides the blue screen
  [[ -n "${ANSWERS:-}" ]] && rm -f "$VARSFILE"
  # Secure Boot firmware keeps its keys safe in SMM, which needs the q35 machine
  SB=(-machine q35,smm=on -global driver=cfi.pflash01,property=secure,value=on)
fi
[[ -n "$CODE" ]] || { echo "No UEFI firmware found. Install edk2-ovmf (x86) or edk2-aarch64 (ARM)." >&2; exit 1; }
# The VM writes its boot settings to its own copy of the variables file.
[[ -f "$VARSFILE" ]] || { cp "$VARS" "$VARSFILE"; chmod u+w "$VARSFILE"; }
FIRMWARE=(-drive "if=pflash,format=raw,readonly=on,file=$CODE"
          -drive "if=pflash,format=raw,file=$VARSFILE")

if [[ "$ARCH" == aarch64 ]]; then
  # ARM's "virt" machine has no VGA and no PS/2: use virtio-gpu and USB input
  QEMU=(qemu-system-aarch64 -machine virt -enable-kvm -cpu host)
  # Emulated: every core its own host thread; pauth-impdef makes pointer checks cheap
  [[ "$ARCH" == "$HOST_ARCH" ]] || QEMU=(qemu-system-aarch64 -machine virt -accel tcg,thread=multi -cpu max,pauth-impdef=on)
  DISPLAY_DEV=(-device virtio-gpu-gl-pci -device qemu-xhci -device usb-kbd -device usb-tablet)
else
  QEMU=(qemu-system-x86_64 -enable-kvm -cpu host "${SB[@]}")
  # The USB tablet points absolutely, so the window never grabs this PC's cursor and
  # QEMU's own menus stay reachable. Ctrl+Alt+G sends every key (Super too) to the VM.
  DISPLAY_DEV=(-device virtio-vga-gl -device qemu-xhci -device usb-tablet)
fi
GL=on
if [[ -n "${VM_NOGL:-}" ]]; then
  GL=off
  DISPLAY_DEV=("${DISPLAY_DEV[@]/virtio-vga-gl/virtio-vga}")
  DISPLAY_DEV=("${DISPLAY_DEV[@]/virtio-gpu-gl-pci/virtio-gpu-pci}")
fi
if [[ -n "${VM_RES:-}" ]]; then
  DISPLAY_DEV[1]+=",edid=on,xres=${VM_RES%x*},yres=${VM_RES#*x}"
fi
SOCK="${VM_SOCKETS:-output}"; mkdir -p "$SOCK"; SOCK_ABS="$(cd "$SOCK" && pwd)"
# A VM still answering on these sockets keeps them: removing them would cut it off
if [ -S "$SOCK/monitor.sock" ] && echo "info status" | socat -T2 - "unix-connect:$SOCK/monitor.sock" >/dev/null 2>&1; then
  echo "A VM is already running on $SOCK/ (scripts/vm-stop.sh stops it)." >&2; exit 1
fi
rm -f "$SOCK/monitor.sock" "$SOCK/serial.sock" "$SOCK/spice.sock"
DISPLAY_ARGS=(-display "gtk,gl=$GL")
VIEWER=""
if [[ -n "${VM_HEADLESS:-}" ]]; then
  [[ $GL == on ]] && DISPLAY_ARGS=(-display egl-headless) || DISPLAY_ARGS=(-display none)
elif [[ -z "${VM_GTK:-}" ]] && command -v remote-viewer >/dev/null 2>&1 \
     && "${QEMU[0]}" -chardev help 2>/dev/null | grep -w spicevmc >/dev/null; then
  # SPICE on a local socket, shown by virt-viewer. The vdagent channel is for guests
  # that run spice-vdagent (clipboard, screen size); Oni Blue resizes without it.
  VIEWER=remote-viewer
  SPICE="unix=on,addr=$SOCK_ABS/spice.sock,disable-ticketing=on"
  [[ $GL == on ]] && SPICE+=",gl=on"
  DISPLAY_ARGS=(-display none -spice "$SPICE" -device virtio-serial-pci
    -chardev spicevmc,id=vdagent,name=vdagent -device virtserialport,chardev=vdagent,name=com.redhat.spice.0)
fi

NIC="-nic user,model=virtio-net-pci"; [[ -n "${VM_NONET:-}" ]] && NIC="-nic none"
TPM=()
if [[ -n "${VM_TPM:-}" ]]; then
  SWTPM="$(command -v swtpm || true)"
  if [[ -z "$SWTPM" ]]; then
    for o in $(nix build nixpkgs#swtpm --no-link --print-out-paths); do
      [[ -x "$o/bin/swtpm" ]] && SWTPM="$o/bin/swtpm"
    done
  fi
  [[ -n "$SWTPM" ]] || { echo "VM_TPM needs swtpm (or nix)" >&2; exit 1; }
  mkdir -p "$SOCK/tpm"; rm -f "$SOCK/tpm/swtpm.sock"
  # swtpm stops by itself when QEMU does (QEMU sends it shutdown on the control socket)
  "$SWTPM" socket --tpm2 --tpmstate "dir=$SOCK_ABS/tpm" --ctrl "type=unixio,path=$SOCK_ABS/tpm/swtpm.sock" \
    --log "file=$SOCK_ABS/tpm/swtpm.log" &
  for _ in $(seq 50); do [[ -S "$SOCK/tpm/swtpm.sock" ]] && break; sleep 0.1; done
  TPM=(-chardev "socket,id=chrtpm,path=$SOCK_ABS/tpm/swtpm.sock" -tpmdev emulator,id=tpm0,chardev=chrtpm -device tpm-tis,tpmdev=tpm0)
fi
mkdir -p output/vmshare   # shared folder: scripts/vm-check.sh gets screenshots back through it
VM=("${QEMU[@]}" -smp 6 -m "${VM_RAM:-8G}"
  "${FIRMWARE[@]}"
  -drive "file=$DISK,if=virtio" "${EXTRA[@]}" "${TPM[@]}"
  "${DISPLAY_DEV[@]}" "${DISPLAY_ARGS[@]}"
  $NIC
  -virtfs local,path=output/vmshare,mount_tag=oniout,security_model=none
  -chardev "socket,id=con0,path=$SOCK/serial.sock,server=on,wait=off,logfile=$SOCK/serial.log"
  -serial chardev:con0
  -monitor "unix:$SOCK/monitor.sock,server,nowait")
[[ -z "$VIEWER" ]] && exec "${VM[@]}"

# With virt-viewer: start the VM, open its window, and stop the VM when the window closes
"${VM[@]}" & QPID=$!
for _ in $(seq 100); do [[ -S "$SOCK/spice.sock" ]] && break; kill -0 "$QPID" 2>/dev/null || break; sleep 0.1; done
[[ -S "$SOCK/spice.sock" ]] || { wait "$QPID"; exit 1; }
remote-viewer --title "ONI BLUE VM" "spice+unix://$SOCK_ABS/spice.sock" & VPID=$!
wait -n "$QPID" "$VPID" || true
kill "$VPID" 2>/dev/null || true
kill "$QPID" 2>/dev/null || true
wait "$QPID" 2>/dev/null || true
