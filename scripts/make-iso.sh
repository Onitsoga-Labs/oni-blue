#!/usr/bin/env bash
# Turn localhost/oni-blue-dx:dev into an offline installer ISO at output/iso/install.iso.
#
#   scripts/make-iso.sh             the Oni Blue installer: a live Oni Blue with our own
#                                   wizard (installer/), the OS image copied onto the ISO
#   scripts/make-iso.sh --anaconda  Fedora's Anaconda installer instead (advanced:
#                                   manual partitions, dual boot). Settings: disk_config/iso.toml
#
# No password: the builder needs real root, so it runs inside a throwaway VM of the
# image itself (bcvk ephemeral), where it is root. Same trick as make-disk.sh: the host
# only needs rootless podman and /dev/kvm, so it also works on NixOS.
# Neither ISO has a test user.
set -euo pipefail
cd "$(dirname "$0")/.."
MODE=live; [ "${1:-}" = --anaconda ] && MODE=anaconda
IMAGE=localhost/oni-blue-dx:dev
INSTALLER=localhost/oni-blue-installer:dev
BIB=quay.io/centos-bootc/bootc-image-builder:latest
# The installed system takes its updates from this name, so the ISO carries the OS
# under the published name, not the local :dev one.
TARGET=ghcr.io/onitsoga-labs/oni-blue-dx:stable
ARCH="$(uname -m)"

# Your podman storage, mounted at the same path inside (see make-disk.sh)
STORE="$(podman info --format '{{.Store.GraphRoot}}')"
case "$STORE" in /home/*) INSIDE="/var$STORE" ;; *) INSIDE="$STORE" ;; esac
mkdir -p output/iso/logs output/tools
printf '[storage]\ndriver = "overlay"\ngraphroot = "%s"\nrunroot = "/run/containers/storage"\n' "$STORE" > output/tools/storage.conf
cp disk_config/iso.toml output/iso/config.toml

podman image exists "$BIB" || podman pull "$BIB"
IMAGES="$IMAGE $BIB"
if [ "$MODE" = live ]; then
  # The live installer: the OS image plus live boot and the wizard (installer/)
  podman build -t "$INSTALLER" --build-arg BASE="$IMAGE" installer
  IMAGES="$IMAGES $INSTALLER"
fi

# Scratch disk for the VM: the image copies and the builder's work files (sparse). It
# grows to about 60 GB with the apps on the stick, so check there's room first: a full
# disk breaks more than the build. Removed at the end, also when the build fails.
NEED=70
FREE="$(df -BG --output=avail output/iso | tail -n 1 | tr -dc 0-9)"
if [ "$FREE" -lt "$NEED" ]; then
  echo "Only ${FREE} GB free here; the ISO build needs about ${NEED} GB." >&2
  echo "Old build leftovers usually free plenty: podman image prune -f --filter until=3h" >&2
  exit 1
fi
rm -f output/iso/scratch.img output/iso/install.iso
trap 'rm -f output/iso/scratch.img' EXIT
truncate -s 120G output/iso/scratch.img

if [ "$MODE" = live ]; then
  BUILD="podman run --rm --privileged --pull=never --security-opt label=type:unconfined_t \\
  -v /var/lib/containers/storage:/var/lib/containers/storage \\
  -v /var/lib/containers/storage/out:/output \\
  -v /var/lib/containers/storage/osbuild:/var/cache/image-builder/store \\
  --entrypoint image-builder $BIB build --progress verbose \\
    --bootc-ref $INSTALLER --bootc-installer-payload-ref $TARGET \\
    --bootc-default-fs btrfs --output-dir /output generic-iso
cp \"\$(find /var/lib/containers/storage/out -name '*.iso' | head -1)\" /run/virtiofs-mnt-iso/install.iso"
else
  # Anaconda's packages come from Fedora's repos: the builder looks them up by OS name
  # and only knows Fedora's, so point it at Fedora's own repos for our version.
  VER="$(podman run --rm "$IMAGE" sh -c '. /usr/lib/os-release; echo $VERSION_ID')"
  FEDORA=https://dl.fedoraproject.org/pub/fedora/linux
  BUILD="podman run --rm --privileged --pull=never --security-opt label=type:unconfined_t \\
  -v /var/lib/containers/storage:/var/lib/containers/storage \\
  -v /var/lib/containers/storage/out:/output \\
  -v /run/virtiofs-mnt-iso/config.toml:/config.toml:ro \\
  $BIB build --type anaconda-iso --rootfs btrfs --progress verbose \\
    --force-repo $FEDORA/releases/$VER/Everything/$ARCH/os/ \\
    --force-repo $FEDORA/updates/$VER/Everything/$ARCH/ \\
    $TARGET
cp /var/lib/containers/storage/out/bootiso/install.iso /run/virtiofs-mnt-iso/install.iso"
fi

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
for img in $IMAGES; do
  CONTAINERS_STORAGE_CONF=/run/ro-view.conf skopeo copy -q "containers-storage:\$img" oci:/var/lib/containers/storage/oci:img
  skopeo copy -q oci:/var/lib/containers/storage/oci:img "containers-storage:\$img"
  rm -rf /var/lib/containers/storage/oci
done
podman tag $IMAGE $TARGET
mkdir -p /var/lib/containers/storage/out /var/lib/containers/storage/osbuild
$BUILD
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
if [ "$MODE" = live ]; then
  # The USB stick's boot menu in Oni Blue's look (the builder writes a plain one)
  podman run --rm --pull=never -v "$PWD/output/iso:/iso:z" \
    -v "$PWD/installer/theme-iso.sh:/theme-iso.sh:ro,z" --entrypoint bash \
    "$INSTALLER" /theme-iso.sh /iso/install.iso
fi
ls -lh output/iso/install.iso
