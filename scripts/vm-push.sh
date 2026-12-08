#!/usr/bin/env bash
# Test VM only. Copy changed files into the running test VM in seconds, without a
# rebuild. /usr goes through a temporary overlay (gone at the VM's next restart, so the
# VM is back to its image then); /etc is copied as is. One full build at the end of a
# batch still checks everything (scripts/build.sh, then scripts/test-vm.sh).
# Needs a VM made by scripts/test-vm.sh or make-disk.sh (its serial login, oni / oni).
#
#   scripts/vm-push.sh system_files/usr/bin/foo system_files/etc/xdg/quickshell/...
#   scripts/vm-push.sh --changed            every file under system_files/ git sees changed
#   scripts/vm-push.sh --restart dms ...    then restart DMS (dms), reload Hyprland (hypr),
#                                           or both (all)
# Folders work too (copied whole). /etc/skel only reaches new accounts: to try a skel
# file on oni, copy it into ~ in the VM yourself.
set -euo pipefail
cd "$(dirname "$0")/.."
RESTART=""; FILES=()
while [ $# -gt 0 ]; do
    case "$1" in
        --restart) RESTART="${2:?--restart dms|hypr|all}"; shift 2 ;;
        --changed)
            while IFS= read -r f; do FILES+=("$f"); done < <(
                git status --porcelain=v1 --untracked-files=all -- system_files \
                | grep -v '^ D\|^D ' | sed 's/^...//; s/.* -> //')
            shift ;;
        -h|--help) sed -n 2,14p "$0"; exit 0 ;;
        *) FILES+=("$1"); shift ;;
    esac
done
[ ${#FILES[@]} -gt 0 ] || { echo "Nothing to push. Name files under system_files/, or --changed." >&2; exit 1; }
case "$RESTART" in ""|dms|hypr|all) ;; *) echo "--restart takes dms, hypr or all" >&2; exit 1 ;; esac
[ -S "${VM_SOCKETS:-output}/serial.sock" ] || { echo "No test VM running (${VM_SOCKETS:-output}/serial.sock missing)." >&2; exit 1; }

# Stage the files in the shared folder, at their paths in the system
STAGE=output/vmshare/push
rm -rf "$STAGE"; mkdir -p "$STAGE/root"
for f in "${FILES[@]}"; do
    f="${f%/}"
    case "$f" in system_files/*) ;; *) echo "Not under system_files/: $f" >&2; exit 1 ;; esac
    [ -e "$f" ] || { echo "Missing: $f" >&2; exit 1; }
    rel="${f#system_files/}"
    mkdir -p "$STAGE/root/$(dirname "$rel")"
    cp -r --preserve=mode,timestamps "$f" "$STAGE/root/$rel"
    echo "/$rel" >> "$STAGE/list"
done

# Runs as root in the VM: overlay /usr once, copy (owned by root), labels, reload
cat > "$STAGE/apply.sh" <<'EOF'
set -u
S=/mnt/oniout/push
if ! touch /usr/.oni-push 2>/dev/null; then
    rpm-ostree usroverlay >/dev/null 2>&1 || bootc usr-overlay >/dev/null 2>&1 || { echo "PUSH-FAIL: no /usr overlay"; exit 1; }
fi
rm -f /usr/.oni-push
# Path by path: copying onto / itself fails, since the root folder is read-only
while IFS= read -r p; do
    mkdir -p "$(dirname "$p")" && cp -rT --preserve=mode "$S/root$p" "$p" || { echo "PUSH-FAIL: copy $p"; exit 1; }
done < "$S/list"
xargs -a "$S/list" restorecon -R 2>/dev/null
systemctl daemon-reload
echo "PUSH-OK $(wc -l < "$S/list") paths"
EOF
case "$RESTART" in
    dms)  AFTER='systemctl --user restart dms' ;;
    hypr) AFTER='HYPRLAND_INSTANCE_SIGNATURE=$(ls /run/user/1000/hypr | head -1) hyprctl reload' ;;
    all)  AFTER='systemctl --user restart dms; HYPRLAND_INSTANCE_SIGNATURE=$(ls /run/user/1000/hypr | head -1) hyprctl reload' ;;
    *)    AFTER=':' ;;
esac

start=$(date +%s)
out=$(scripts/vm-exec.sh "echo oni | sudo -S -p '' -v; sudo mkdir -p /mnt/oniout; mountpoint -q /mnt/oniout || sudo mount -t 9p oniout /mnt/oniout; sudo bash /mnt/oniout/push/apply.sh; systemctl --user daemon-reload; $AFTER" 12)
echo "$out" | grep -v '^\s*$' | tail -5
echo "$out" | grep -q 'PUSH-OK' || { echo "Push failed (see above). Is the VM at its login or desktop?" >&2; exit 1; }
sed 's/^/  /' "$STAGE/list"
echo "Pushed in $(( $(date +%s) - start )) s. It lasts until the VM restarts."
