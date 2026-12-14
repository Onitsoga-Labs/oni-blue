#!/usr/bin/env bash
# Free disk space from things we can always rebuild. Shows what it would free; add --do to delete.
#   scripts/prune.sh          list only
#   scripts/prune.sh --do     delete
# Never touches git, source files, or the newest image of each name. Refuses while a build or VM runs.
# Runs on the host (podman there), or in the sandbox for the repo part only.
set -u
cd "$(dirname "$0")/.." || exit 1
do_it=0; [ "${1:-}" = "--do" ] && do_it=1
root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
size() { du -sh "$1" 2>/dev/null | cut -f1; }
free() { df -h "$root" | awk 'END{print $4" free"}'; }

if pgrep -f '^([^ ]*/)?(podman build|buildah|image-builder|bcvk|qemu-system)' >/dev/null; then
  echo "A build or VM is running. Stop it first, then run this again."; exit 1
fi
echo "Before: $(free)"

drop() { # drop PATH...  (a path that exists is listed, or removed with --do)
  for p in "$@"; do
    [ -e "$p" ] || continue
    echo "  $(size "$p")	$p"
    [ "$do_it" = 1 ] && rm -rf -- "$p"
  done
}

echo "Repo, rebuilt by the scripts that need them:"
for out in "$root/output" "$root"/.claude/worktrees/*/output; do
  [ -d "$out" ] || continue
  # Disk and ISO images: the next test makes a new one.
  while IFS= read -r f; do drop "$f"; done < <(find "$out" -type f \( -name '*.qcow2' -o -name '*.iso' -o -name '*.raw' -o \( -name '*.img' -size +50M \) \) 2>/dev/null)
  # Copies of the OS image for the VM, downloads, test models.
  drop "$out/vmshare/oci" "$out/vmshare/appimages" "$out/vmshare"/*.rpm "$out/blender-test" "$out/vxmodels" "$out/vxempty"
  # Logs older than a week.
  while IFS= read -r f; do drop "$f"; done < <(find "$out" -maxdepth 2 -type f -name '*.log' -mtime +7 2>/dev/null)
done
# Website dependencies in worktrees: `npm install` brings them back.
drop "$root"/.claude/worktrees/*/web/node_modules "$root"/.claude/worktrees/*/web/dist

if command -v podman >/dev/null; then
  echo "Podman (untagged images, then build cache, then stopped containers):"
  podman system df | sed 's/^/  /'
  if [ "$do_it" = 1 ]; then
    # --filter until=3h keeps whatever a build made in the last hours.
    podman image prune -f --filter until=3h >/dev/null
    podman builder prune -f --filter until=72h >/dev/null 2>&1
    podman container prune -f >/dev/null
    podman volume prune -f >/dev/null
  else
    echo "  would remove untagged images older than 3 h, build cache older than 3 days, stopped containers"
  fi
  echo "  Tagged images that pile up (keep :dev, :vmtest and the latest of each; remove the rest by hand):"
  podman images --sort size --format '  {{.Size}}  {{.Repository}}:{{.Tag}}' | grep -v '<none>' | tac | head -8
else
  echo "podman not found here; run this on the host to prune images (flatpak-spawn --host)."
fi
[ "$do_it" = 1 ] && echo "After: $(free)" || echo "Nothing deleted. Run with --do to delete."
