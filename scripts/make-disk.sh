#!/usr/bin/env bash
# Turn localhost/oni-blue-dx:dev into a bootable qcow2 at output/qcow2/disk.qcow2
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/lib.sh
mkdir -p output
"${SUDO[@]}" podman run --rm "${TTY_FLAGS[@]}" --privileged --pull=newer \
  --security-opt label=type:unconfined_t \
  -v "$PWD/disk_config/config.toml:/config.toml:ro" \
  -v "$PWD/output:/output" \
  -v /var/lib/containers/storage:/var/lib/containers/storage \
  quay.io/centos-bootc/bootc-image-builder:latest \
  --type qcow2 --rootfs btrfs --config /config.toml localhost/oni-blue-dx:dev
# Let the normal user (and QEMU) read the disk
"${SUDO[@]}" chown -R "$OWNER" output
