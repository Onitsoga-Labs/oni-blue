#!/usr/bin/env bash
# Build the NVIDIA images (x86_64) from a DX image already built (scripts/build.sh), then
# repack them like CI publishes them (scripts/rechunk.sh). nvidia/Containerfile says what
# goes in. CI runs this too (.github/workflows/image.yml). Needs cosign and jq.
#   scripts/build-nvidia.sh                  both: oni-blue-dx-nvidia and oni-blue-dx-nvidia-legacy
#   scripts/build-nvidia.sh nvidia-legacy    one of them
# Environment:
#   BASE=localhost/oni-blue-dx:dev      the DX image to build on
#   OUT=localhost/oni-blue-dx           names become $OUT-<variant>:$TAG
#   TAG=dev
#   VERSION=45.20261207.95              the version label (default: BASE's own)
#   AKMODS_TAG=main-45-<kernel>         force a driver build (testing the kernel switch)
#   ONI_RECHUNK=0                       skip the repack
set -euo pipefail
cd "$(dirname "$0")/.."
BASE="${BASE:-localhost/oni-blue-dx:dev}"
OUT="${OUT:-localhost/oni-blue-dx}"
TAG="${TAG:-dev}"
VARIANTS=("$@"); [ ${#VARIANTS[@]} -gt 0 ] || VARIANTS=(nvidia nvidia-legacy)
FV="$(sed -n 's/^ARG FEDORA_VERSION=//p' Containerfile)"
VERSION="${VERSION:-$(podman image inspect "$BASE" --format '{{index .Labels "org.opencontainers.image.version"}}')}"
KVER="$(podman run --rm --pull=never --entrypoint /usr/bin/ls "$BASE" /usr/lib/modules)"
case "$KVER" in *.x86_64) ;; *) echo "NVIDIA images are x86_64 only; $BASE has kernel '$KVER'" >&2; exit 1 ;; esac

for v in "${VARIANTS[@]}"; do
  case "$v" in nvidia) driver=nvidia-open ;; nvidia-legacy) driver=nvidia-lts ;;
    *) echo "Unknown variant '$v' (nvidia or nvidia-legacy)" >&2; exit 1 ;; esac
  # The driver built for DX's own kernel; if Universal Blue hasn't built it yet, their
  # newest, and nvidia/build.sh switches to the kernel that one was built for
  tag="${AKMODS_TAG:-main-$FV-${KVER%.x86_64}}"
  if ! skopeo inspect --no-tags "docker://ghcr.io/ublue-os/akmods-$driver:$tag" >/dev/null 2>&1; then
    echo "No $driver driver for kernel $KVER yet: using main-$FV (the build switches kernels)"
    tag="main-$FV"
  fi
  # Universal Blue signs every driver image. Check the signature with their key
  # (nvidia/ublue-akmods.pub, from github.com/ublue-os/akmods) and build from the digest it
  # covers: a tag moved by someone else can't put other kernel modules in the image.
  command -v cosign >/dev/null || { echo "Needs cosign, to check the NVIDIA driver's signature" >&2; exit 1; }
  dig="$(cosign verify --key nvidia/ublue-akmods.pub "ghcr.io/ublue-os/akmods-$driver:$tag" 2>/dev/null \
    | jq -er '.[0].critical.image["docker-manifest-digest"]')" \
    || { echo "akmods-$driver:$tag has no valid Universal Blue signature" >&2; exit 1; }
  echo "== $OUT-$v:$TAG from $BASE, driver akmods-$driver:$tag ($dig, signed by Universal Blue)"
  podman build -f nvidia/Containerfile \
    --build-arg "BASE=$BASE" --build-arg "DRIVER=$driver" --build-arg "AKMODS_TAG=$tag@$dig" --build-arg "VARIANT=$v" \
    --label "org.opencontainers.image.version=$VERSION" \
    --label "org.opencontainers.image.title=oni-blue-dx-$v" \
    -t "$OUT-$v:$TAG" .
  [ "${ONI_RECHUNK:-1}" = 0 ] || scripts/rechunk.sh "$OUT-$v:$TAG"
done
