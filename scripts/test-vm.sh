#!/usr/bin/env bash
# One command to test Oni Blue in a VM: build the image, make the disk, boot it.
# Asks for your password ONCE (the build steps run in a single sudo session).
# Boots only inside QEMU; never touches this computer's bootloader.
#   scripts/test-vm.sh          build + disk + boot
#   scripts/test-vm.sh --boot   just boot the last disk
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/lib.sh

if [ "${1:-}" != "--boot" ]; then
  "${SUDO[@]}" bash -c 'scripts/build.sh && scripts/make-disk.sh'
fi

test -s output/qcow2/disk.qcow2 || { echo "No VM disk found in output/qcow2/" >&2; exit 1; }
echo "=== Starting the Oni Blue VM (login: oni / oni) ==="
exec scripts/run-vm.sh
