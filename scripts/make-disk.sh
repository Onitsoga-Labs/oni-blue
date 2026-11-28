#!/usr/bin/env bash
# Turn localhost/oni-blue-dx:dev into a bootable qcow2 at output/qcow2/disk.qcow2.
# No password: bcvk (the bootc project's VM tool) installs the image from a small
# throwaway VM. It runs inside the image itself, which ships bcvk, podman and QEMU, so
# the host only needs rootless podman and /dev/kvm. That also works on NixOS, where bcvk
# can't run directly (it expects a normal /usr on the host).
# The disk gets a test-only layer with the login oni / oni (scripts/vm-test-layer/);
# the published image never has it.
set -euo pipefail
cd "$(dirname "$0")/.."
IMAGE=localhost/oni-blue-dx:dev
TEST=localhost/oni-blue-dx:vmtest
ARCH="$(uname -m)"

# Your podman storage, mounted at the same path inside (podman checks the path).
# The image's /home is a link to /var/home, so the mount goes under /var.
STORE="$(podman info --format '{{.Store.GraphRoot}}')"
case "$STORE" in /home/*) INSIDE="/var$STORE" ;; *) INSIDE="$STORE" ;; esac
mkdir -p output/qcow2 output/tools
printf '[storage]\ndriver = "overlay"\ngraphroot = "%s"\nrunroot = "/run/containers/storage"\n' "$STORE" > output/tools/storage.conf

podman build -q -t "$TEST" --build-arg BASE="$IMAGE" scripts/vm-test-layer >/dev/null

rm -f output/qcow2/disk.qcow2
podman run --rm --privileged --device /dev/kvm --device /dev/fuse --security-opt label=disable \
  -v "$STORE:$INSIDE" \
  -v "$PWD/output/tools/storage.conf:/etc/containers/storage.conf:ro" \
  -v "$PWD/output/qcow2:/out" \
  "$IMAGE" \
  bcvk to-disk --format qcow2 --filesystem btrfs --disk-size 40G \
    --karg console=ttyS0,115200n8 --karg console=tty0 \
    "$TEST" /out/disk.qcow2
# A new disk starts with fresh boot settings
rm -f "output/VARS-$ARCH.fd"
