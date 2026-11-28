#!/usr/bin/env bash
# Turn localhost/oni-blue-dx:dev into an offline installer ISO at output/iso/install.iso.
# No password: bootc-image-builder needs real root, so it runs inside a throwaway VM of
# the image itself (bcvk ephemeral), where it is root. Same trick as make-disk.sh: the
# host only needs rootless podman and /dev/kvm, so it also works on NixOS.
# The ISO has no test user. Settings: disk_config/iso.toml.
set -euo pipefail
cd "$(dirname "$0")/.."
IMAGE=localhost/oni-blue-dx:dev
BIB=quay.io/centos-bootc/bootc-image-builder:latest
# The installed system follows this name for updates (bootc switch), so the ISO is
# built from the published name, not the local :dev one.
TARGET=ghcr.io/onitsoga-labs/oni-blue-dx:stable
ARCH="$(uname -m)"
# The builder finds Anaconda's packages by the image's OS name, and it only knows
# Fedora's. Oni Blue is Fedora underneath, so point it at Fedora's own repos.
VER="$(podman run --rm "$IMAGE" sh -c '. /usr/lib/os-release; echo $VERSION_ID')"
FEDORA=https://dl.fedoraproject.org/pub/fedora/linux

# Your podman storage, mounted at the same path inside (see make-disk.sh)
STORE="$(podman info --format '{{.Store.GraphRoot}}')"
case "$STORE" in /home/*) INSIDE="/var$STORE" ;; *) INSIDE="$STORE" ;; esac
mkdir -p output/iso/logs output/tools
printf '[storage]\ndriver = "overlay"\ngraphroot = "%s"\nrunroot = "/run/containers/storage"\n' "$STORE" > output/tools/storage.conf
cp disk_config/iso.toml output/iso/config.toml

podman image exists "$BIB" || podman pull "$BIB"

# Scratch disk for the VM: the image copy and the builder's work files (sparse)
rm -f output/iso/scratch.img output/iso/install.iso
truncate -s 80G output/iso/scratch.img

# Runs as root in the VM (a file, since ssh would re-split a quoted command)
cat > output/iso/inner.sh <<EOF_INNER
set -eux
mkfs.xfs -q /dev/disk/by-id/virtio-scratch
mkdir -p /var/lib/containers/storage
mount /dev/disk/by-id/virtio-scratch /var/lib/containers/storage
mkdir -p /var/lib/containers/storage/tmp
mount --bind /var/lib/containers/storage/tmp /var/tmp   # the VM's own /var/tmp is small
# Your storage is read-only here, so read it as an extra image store (no locks)
# and copy each image through a plain folder into root's own storage.
printf '[storage]\ndriver = "overlay"\ngraphroot = "/var/lib/containers/storage/ro-view"\nrunroot = "/run/ro-view"\n[storage.options]\nadditionalimagestores = ["/run/virtiofs-mnt-hoststorage"]\n' > /run/ro-view.conf
for img in $IMAGE $BIB; do
  CONTAINERS_STORAGE_CONF=/run/ro-view.conf skopeo copy -q "containers-storage:\$img" oci:/var/lib/containers/storage/oci:img
  skopeo copy -q oci:/var/lib/containers/storage/oci:img "containers-storage:\$img"
  rm -rf /var/lib/containers/storage/oci
done
podman tag $IMAGE $TARGET
mkdir -p /var/lib/containers/storage/out
podman run --rm --privileged --pull=never --security-opt label=type:unconfined_t \
  -v /var/lib/containers/storage:/var/lib/containers/storage \
  -v /var/lib/containers/storage/out:/output \
  -v /run/virtiofs-mnt-iso/config.toml:/config.toml:ro \
  $BIB build --type anaconda-iso --rootfs btrfs --progress verbose \\
    --force-repo "$FEDORA/releases/$VER/Everything/$ARCH/os/" \\
    --force-repo "$FEDORA/updates/$VER/Everything/$ARCH/" \\
    $TARGET
cp /var/lib/containers/storage/out/bootiso/install.iso /run/virtiofs-mnt-iso/install.iso
echo ISO-OK
EOF_INNER

podman run --rm --privileged --device /dev/kvm --device /dev/fuse --security-opt label=disable \
  -v "$STORE:$INSIDE" \
  -v "$PWD/output/tools/storage.conf:/etc/containers/storage.conf:ro" \
  -v "$PWD/output/iso:/iso" \
  "$IMAGE" \
  bcvk ephemeral run-ssh --memory 8G --vcpus "$(nproc)" --bind-storage-ro \
    --bind /iso:iso --mount-disk-file /iso/scratch.img:scratch \
    --karg systemd.wants=sshd.service --log-dir console=/iso/logs \
    "$IMAGE" bash /run/virtiofs-mnt-iso/inner.sh

rm -f output/iso/scratch.img output/iso/inner.sh
ls -lh output/iso/install.iso
