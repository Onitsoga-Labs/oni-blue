#!/usr/bin/env bash
# Repack the built image into package-sized layers (rpm-ostree's "chunked" OCI image).
#
#   scripts/rechunk.sh [IMAGE]     default localhost/oni-blue-dx:dev, replaced in place
#
# Why: a Containerfile only adds layers. Packages we remove from the Silverblue base
# stay in its layers (hidden, but still copied at install and kept on disk), and our
# whole build is one big layer that every update downloads again. Repacking builds the
# image again from its final files: removed files are really gone, and each package
# lands in a layer of its own, so an update downloads only the packages that changed.
# The same step runs in CI before publishing (.github/workflows/build.yml).
#
# Rootless, no password: the image's own rpm-ostree runs in a privileged container
# that sees your podman storage.
set -euo pipefail
cd "$(dirname "$0")/.."
IMAGE="${1:-localhost/oni-blue-dx:dev}"
# The last run's result: removed at the end (6+ GB that shares nothing with the new one)
LAST="$IMAGE-last-repack"
old="$(podman image inspect --format '{{.Id}}' "$LAST" 2>/dev/null || true)"
# Your podman storage, at the same path inside (its database remembers the path).
# In the image /home is a link to /var/home, so a home folder mounts under /var.
STORE="$(podman info --format '{{.Store.GraphRoot}}')"
case "$STORE" in /home/*) INSIDE="/var$STORE" ;; *) INSIDE="$STORE" ;; esac
mkdir -p output/tools
printf '[storage]\ndriver = "overlay"\ngraphroot = "%s"\nrunroot = "/run/containers/storage"\n' "$STORE" > output/tools/rechunk-storage.conf
podman run --rm --privileged --security-opt label=disable \
  -v "$STORE:$INSIDE" -v "$PWD/output/tools/rechunk-storage.conf:/etc/containers/storage.conf:ro" \
  --entrypoint /usr/bin/rpm-ostree "$IMAGE" \
  compose build-chunked-oci --bootc --format-version=1 --max-layers 96 \
  --from "$IMAGE" --output "containers-storage:$IMAGE-chunked"
podman tag "$IMAGE-chunked" "$IMAGE" "$LAST"
podman rmi "$IMAGE-chunked" >/dev/null
# Best effort: podman keeps it if something still uses it (an installer image built on it)
[ -z "$old" ] || [ "$old" = "$(podman image inspect --format '{{.Id}}' "$IMAGE")" ] ||
  podman rmi "$old" >/dev/null 2>&1 || true
echo "repacked $IMAGE: $(podman inspect "$IMAGE" --format '{{len .RootFS.Layers}} layers, {{.Size}} bytes')"
