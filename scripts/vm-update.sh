#!/usr/bin/env bash
# Test VM only. Update the running test VM to the image you just built, instead of making
# a new disk (make-disk.sh copies all ~8 GB, ~9 min). The VM reads only the layers that
# changed, through the shared folder, then restarts into the new version (~2 min).
# Your account, settings and files in the VM stay as they are, like a real update.
# Make a new disk (make-disk.sh) when you test a first boot, first login or the installer.
#   ONI_RECHUNK=0 scripts/build.sh && scripts/vm-update.sh
#   IMAGE=localhost/oni-blue-dx-nvidia:dev scripts/vm-update.sh   another image (default: DX)
set -euo pipefail
cd "$(dirname "$0")/.."
[ -S "${VM_SOCKETS:-output}/serial.sock" ] || { echo "No test VM running (scripts/test-vm.sh --boot first)." >&2; exit 1; }
OCI=output/vmshare/oci
start=$(date +%s)

# The image with the test login on top, as make-disk.sh makes it
podman build -q -t localhost/oni-blue-dx:vmtest --build-arg BASE="${IMAGE:-localhost/oni-blue-dx:dev}" scripts/vm-test-layer >/dev/null
# Into the shared folder as an OCI layout; layers already there are skipped
mkdir -p output/vmshare
podman push -q --remove-signatures localhost/oni-blue-dx:vmtest "oci:$OCI:vmtest"
# Drop layers no export uses any more, so the folder doesn't grow with every build
keep="$(jq -r '.manifests[].digest' "$OCI/index.json" | while read -r m; do
    echo "$m"; jq -r '.config.digest, .layers[].digest' "$OCI/blobs/${m/://}"; done | sort -u)"
for b in "$OCI"/blobs/sha256/*; do
    grep -qx "sha256:$(basename "$b")" <<<"$keep" || rm -f "$b"
done
t() { echo "[$(( $(date +%s) - start ))s] $*"; }
t "exported ($(du -sh "$OCI" | cut -f1) in the shared folder)"

# In the VM: switch to the shared image the first time, then just update from it
out="$(scripts/vm-exec.sh "echo oni | sudo -S -p '' -v; sudo mkdir -p /mnt/oniout; mountpoint -q /mnt/oniout || sudo mount -t 9p -o trans=virtio,version=9p2000.L,msize=1048576 oniout /mnt/oniout; if sudo bootc status --format json | grep -q '\"image\": *\"/mnt/oniout/oci:vmtest\"'; then sudo bootc upgrade; else sudo bootc switch --transport oci /mnt/oniout/oci:vmtest; fi 2>&1 | grep -E 'layers|Queued|rror'; sudo bootc status --format json | grep -q '\"staged\": *{' && echo UPDATE-WAITING; echo UPDATE-END" 900)"
echo "$out" | grep -vE '^\s*$|UPDATE-|sudo' || true
grep -q UPDATE-END <<<"$out" || { echo "The update in the VM didn't finish (see ${VM_SOCKETS:-output}/serial.log)." >&2; exit 1; }
grep -q 'rror' <<<"$out" && { echo "The update in the VM failed (above)." >&2; exit 1; }
grep -q UPDATE-WAITING <<<"$out" || { echo "The VM already runs this version."; exit 0; }
t "the VM has the update"

# Restart into it and wait for the desktop. The test disk keeps /boot on the root partition:
# a read-only bind of it, under an automount from systemd 262's gpt-auto generator that
# lets go after 2 idle minutes. The update is written at shutdown, and every build changes
# the boot entries (oni.build, in the Containerfile), so ostree writes to /boot each time.
# It can't make that bind writable itself ("Remounting /boot read-write: Invalid
# argument"), and the VM comes back on the old version. So /boot gets mounted and made
# writable right before the restart. Don't stop boot.mount instead: ostree's finalize
# service requires /boot, so stopping it runs the finalize at once, racing the unmount
# ("symlinkat: Read-only file system"). Installed PCs have /boot on its own partition
# in fstab, which ostree remounts itself (2026-12-07).
# Check it took: twice on 2026-12-07 the VM restarted with /boot still read-only, and with
# 10 s and no output this step couldn't say why. Done by hand, the same lines worked.
rw="$(scripts/vm-exec.sh "echo oni | sudo -S -p '' -v; sudo systemctl start boot.mount; sudo mount -o remount,bind,rw /boot; sudo touch /boot/.oni-rw && sudo rm /boot/.oni-rw && echo BOOT-RW; sudo systemd-run --on-active=2 systemctl reboot" 40 || true)"
grep -q BOOT-RW <<<"$rw" || echo "/boot didn't become writable in the VM; the update may not be written at shutdown." >&2
sleep 15
scripts/vm-ready.sh
want="$(jq -r '.manifests[] | select(.annotations["org.opencontainers.image.ref.name"] == "vmtest") | .digest' "$OCI/index.json")"
got="$(scripts/vm-exec.sh "echo oni | sudo -S -p '' -v; sudo bootc status --format json | jq -r .status.booted.image.imageDigest" 15 | grep -o 'sha256:[0-9a-f]*' | tail -1 || true)"
[ -n "$got" ] || { echo "The VM didn't say which version it runs (bootc status over the serial console)." >&2; exit 1; }
[ "$got" = "$want" ] || { echo "The VM restarted on the old version: the update wasn't written at shutdown (journalctl -b -1 -u ostree-finalize-staged in the VM)." >&2; exit 1; }
t "VM updated and back on the desktop"
