#!/usr/bin/env bash
# Turn localhost/oni-blue-dx:dev into an offline installer ISO at output/iso/install.iso.
#
#   scripts/make-iso.sh             the Oni Blue installer: a live Oni Blue with our own
#                                   wizard (installer/), the OS image copied onto the ISO
#   scripts/make-iso.sh --anaconda  Fedora's Anaconda installer instead (advanced:
#                                   manual partitions, dual boot). Settings: disk_config/iso.toml
#   scripts/make-iso.sh --no-vm     build as root right here (sudo) instead of in a VM: CI's
#                                   runners, which have passwordless sudo
# Environment:
#   IMAGE=localhost/oni-blue-dx:dev     the live system on the stick (and the build VM)
#   PAYLOAD=$IMAGE                      the image it installs, e.g. localhost/oni-blue-dx-nvidia:dev.
#                                       The NVIDIA installers keep the standard live system:
#                                       it starts on any graphics card.
#   ONI_IMAGE=<payload's IMAGE_ID>      the published name updates come from (oni-blue-dx-nvidia)
#
# No password: the builder needs real root, so it runs inside a throwaway VM of the
# image itself (bcvk ephemeral), where it is root. Same trick as make-disk.sh: the host
# only needs rootless podman and /dev/kvm, so it also works on NixOS.
# Neither ISO has a test user.
set -euo pipefail
cd "$(dirname "$0")/.."
MODE=live NOVM=0
for a in "$@"; do
  case "$a" in --anaconda) MODE=anaconda ;; --no-vm) NOVM=1 ;;
    *) echo "Unknown option $a" >&2; exit 1 ;; esac
done
IMAGE="${IMAGE:-localhost/oni-blue-dx:dev}"
PAYLOAD="${PAYLOAD:-$IMAGE}"
INSTALLER=localhost/oni-blue-installer:dev
# The ISO builder, pinned to one digest (it covers every architecture): a moved :latest
# can't change what builds the ISOs. Renovate proposes newer ones (renovate.json).
BIB_PIN=quay.io/centos-bootc/bootc-image-builder:latest@sha256:b928804ca5b4c221d420ce6c41e30874513175031a14da2226ea0f2f33ccf1e5
BIB=localhost/oni-iso-builder:pinned
# The installed system takes its updates from this name, so the ISO carries the OS
# under the published name, not the local :dev one.
NAME="${ONI_IMAGE:-$(podman run --rm --pull=never --entrypoint sh "$PAYLOAD" -c '. /usr/lib/os-release; echo "${IMAGE_ID:-oni-blue-dx}"')}"
case "$NAME" in oni-blue|oni-blue-dx|oni-blue-dx-nvidia|oni-blue-dx-nvidia-legacy|oni-blue-nvidia|oni-blue-nvidia-legacy) ;;
  *) echo "Unknown image name '$NAME'" >&2; exit 1 ;; esac
TARGET="ghcr.io/onitsoga-labs/$NAME:stable"
ARCH="$(uname -m)"
echo "Installer for $TARGET (from $PAYLOAD), live system $IMAGE"

# Your podman storage, mounted at the same path inside (see make-disk.sh)
STORE="$(podman info --format '{{.Store.GraphRoot}}')"
case "$STORE" in /home/*) INSIDE="/var$STORE" ;; *) INSIDE="$STORE" ;; esac
mkdir -p output/iso/logs output/tools
printf '[storage]\ndriver = "overlay"\ngraphroot = "%s"\nrunroot = "/run/containers/storage"\n' "$STORE" > output/tools/storage.conf
cp disk_config/iso.toml output/iso/config.toml

# Where the root part runs, and the paths it sees there:
#   ISODIR  output/iso       SROOT  root's image storage, the image copies and work files
#   HOSTRO  your storage (read-only)
if [ "$NOVM" = 1 ]; then
  ISODIR="$PWD/output/iso" SROOT="$PWD/output/iso/work/storage" HOSTRO="$STORE"
else
  ISODIR=/run/virtiofs-mnt-iso SROOT=/var/lib/containers/storage HOSTRO=/run/virtiofs-mnt-hoststorage
fi

podman pull -q "$BIB_PIN" >/dev/null
podman tag "$BIB_PIN" "$BIB"
IMAGES="$PAYLOAD $BIB"
if [ "$MODE" = live ]; then
  # The live installer: the OS image plus live boot and the wizard (installer/)
  podman build -t "$INSTALLER" --build-arg BASE="$IMAGE" --build-arg PAYLOAD="$TARGET" installer
  IMAGES="$IMAGES $INSTALLER"
fi

# Scratch space: the image copies and the builder's work files. It grows to about 60 GB
# with the apps on the stick, so check there's room first: a full disk breaks more than
# the build. Removed at the end, also when the build fails.
NEED="${ISO_NEED_GB:-70}"
FREE="$(df -BG --output=avail output/iso | tail -n 1 | tr -dc 0-9)"
if [ "$FREE" -lt "$NEED" ]; then
  echo "Only ${FREE} GB free here; the ISO build needs about ${NEED} GB." >&2
  echo "Old build leftovers usually free plenty: podman image prune -f --filter until=3h" >&2
  exit 1
fi
rm -f output/iso/install.iso
if [ "$NOVM" = 1 ]; then
  # Root's podman storage mounts its overlay folder onto itself, and that mount stays
  # after the build: unmount everything under work/ (deepest first) before removing it
  clean_work() {
    { findmnt -rn -o TARGET | grep "^$PWD/output/iso/work" || true; } | sort -r | while read -r m; do sudo umount -l "$m"; done
    sudo rm -rf output/iso/work
  }
  clean_work
  trap clean_work EXIT
  mkdir -p output/iso/work/tmp
  # Root's own storage for this build only, in the work folder
  printf '[storage]\ndriver = "overlay"\ngraphroot = "%s"\nrunroot = "/run/oni-iso-storage"\n' "$SROOT" > output/iso/work/storage.conf
  # ...and podman's own database outside it. The builder runs podman again inside its
  # container on the same storage, seen there as /var/lib/containers/storage, and that
  # podman refuses a database made under another path ("database configuration mismatch")
  printf '[engine]\nstatic_dir = "%s"\n' "$PWD/output/iso/work/libpod" > output/iso/work/containers.conf
else
  rm -f output/iso/scratch.img
  trap 'rm -f output/iso/scratch.img' EXIT
  truncate -s 120G output/iso/scratch.img
fi

if [ "$MODE" = live ]; then
  BUILD="podman run --rm --privileged --pull=never --network host --security-opt label=type:unconfined_t \\
  -v $SROOT:/var/lib/containers/storage \\
  -v $SROOT/out:/output \\
  -v $SROOT/osbuild:/var/cache/image-builder/store \\
  --entrypoint image-builder $BIB build --progress verbose \\
    --bootc-ref $INSTALLER --bootc-installer-payload-ref $TARGET \\
    --bootc-default-fs btrfs --output-dir /output generic-iso
cp \"\$(find $SROOT/out -name '*.iso' | head -1)\" $ISODIR/install.iso"
else
  # Anaconda's packages come from Fedora's repos: the builder looks them up by OS name
  # and only knows Fedora's, so point it at Fedora's own repos for our version.
  VER="$(podman run --rm "$PAYLOAD" sh -c '. /usr/lib/os-release; echo $VERSION_ID')"
  FEDORA=https://dl.fedoraproject.org/pub/fedora/linux
  BUILD="podman run --rm --privileged --pull=never --network host --security-opt label=type:unconfined_t \\
  -v $SROOT:/var/lib/containers/storage \\
  -v $SROOT/out:/output \\
  -v $ISODIR/config.toml:/config.toml:ro \\
  $BIB build --type anaconda-iso --rootfs btrfs --progress verbose \\
    --force-repo $FEDORA/releases/$VER/Everything/$ARCH/os/ \\
    --force-repo $FEDORA/updates/$VER/Everything/$ARCH/ \\
    $TARGET
cp $SROOT/out/bootiso/install.iso $ISODIR/install.iso"
fi

# Runs as root (a file, since ssh would re-split a quoted command)
{
  echo 'set -eux'
  if [ "$NOVM" = 0 ]; then cat <<EOF_VM
mkfs.xfs -q /dev/disk/by-id/virtio-scratch
mkdir -p $SROOT
mount /dev/disk/by-id/virtio-scratch $SROOT
mkdir -p $SROOT/tmp
mount --bind $SROOT/tmp /var/tmp   # the VM's own /var/tmp is small
EOF_VM
  fi
  cat <<EOF_INNER
mkdir -p $SROOT
# Your storage is read-only here, so read it as an extra image store (no locks) of an
# empty store, and copy each image straight into root's own storage: one copy, no
# compressing. (Until ONI-173 each image went through an OCI folder, gzipped there and
# unpacked again: two copies. 779 MB took 7-9 s that way and 3 s in one copy.)
RO="containers-storage:[overlay@$SROOT/ro-view+/run/oni-ro-view:overlay.imagestore=$HOSTRO]"
for img in $IMAGES; do
  t=\$SECONDS
  skopeo copy -q "\$RO\$img" "containers-storage:\$img"
  echo "copied \$img in \$((SECONDS - t)) s"
done
podman tag $PAYLOAD $TARGET
mkdir -p $SROOT/out $SROOT/osbuild
$BUILD
echo ISO-OK
EOF_INNER
} > output/iso/inner.sh

if [ "$NOVM" = 1 ]; then
  # Real root right here: CI's ARM runners have passwordless sudo, and no KVM for a VM
  sudo env CONTAINERS_STORAGE_CONF="$PWD/output/iso/work/storage.conf" TMPDIR="$PWD/output/iso/work/tmp" \
    CONTAINERS_CONF_OVERRIDE="$PWD/output/iso/work/containers.conf" bash output/iso/inner.sh
  sudo chown "$(id -u):$(id -g)" output/iso/install.iso
else
  # The builder VM is the OS image, and bcvk gets in over ssh. Two things in the image keep
  # it out ("Timeout waiting for readiness after 240s"), so for this VM only: Oni Blue's
  # firewall closes port 22 (masked here), and systemd 262's provision.conf makes
  # /root/.ssh (bcvk's key) before tmpfiles makes /var/roothome, which /root links to
  # (this unit makes the folder first). The installed system keeps both as they are.
  mkdir -p output/iso/units/system
  cat > output/iso/units/system/oni-roothome.service <<'EOF_UNIT'
[Unit]
Description=Make /var/roothome before tmpfiles (bcvk's ssh key goes in /root/.ssh)
DefaultDependencies=no
After=local-fs.target
Before=systemd-tmpfiles-setup.service
[Service]
Type=oneshot
ExecStart=/usr/bin/mkdir -p -m 0700 /var/roothome
EOF_UNIT

  podman run --rm --privileged --device /dev/kvm --device /dev/fuse --security-opt label=disable \
    -v "$STORE:$INSIDE" \
    -v "$PWD/output/tools/storage.conf:/etc/containers/storage.conf:ro" \
    -v "$PWD/output/iso:/iso" \
    "$IMAGE" \
    bcvk ephemeral run-ssh --memory 8G --vcpus "$(nproc)" --bind-storage-ro \
      --bind /iso:iso --mount-disk-file /iso/scratch.img:scratch \
      --systemd-units /iso/units --karg systemd.wants=oni-roothome.service \
      --karg systemd.mask=oni-firewall.service \
      --karg systemd.wants=sshd.service --log-dir console=/iso/logs \
      "$IMAGE" bash /run/virtiofs-mnt-iso/inner.sh
fi

rm -f output/iso/scratch.img output/iso/inner.sh
if [ "$MODE" = live ]; then
  # The USB stick's boot menu in Oni Blue's look (the builder writes a plain one)
  podman run --rm --pull=never -v "$PWD/output/iso:/iso:z" \
    -v "$PWD/installer/theme-iso.sh:/theme-iso.sh:ro,z" --entrypoint bash \
    "$INSTALLER" /theme-iso.sh /iso/install.iso
fi
ls -lh output/iso/install.iso
