#!/usr/bin/env bash
# CI's boot test: boot an image in a throwaway VM (bcvk, rootless, x86 with KVM) and run
# its own self-test. Writes self-test.txt, greenboot.txt and console.txt into DIR and
# exits 0 only when the self-test reports 0 failed. .github/workflows/image.yml runs it
# for every x86 image (DX and the NVIDIA ones: those boot here without an NVIDIA card).
#   scripts/boot-test.sh localhost/oni-blue-dx:amd64 result/oni-blue-dx
set -uo pipefail
IMAGE="${1:?usage: boot-test.sh <image> <dir>}"
DIR="${2:?usage: boot-test.sh <image> <dir>}"
NAME="oni-test-$$"
mkdir -p "$DIR"
# sshd is off on Oni Blue (a desktop) and its firewall closes port 22: start sshd and
# skip the firewall only in this test VM, so bcvk can get in
bcvk ephemeral run -d --rm -K --console --name "$NAME" --memory 6G --vcpus 4 \
  --karg systemd.wants=sshd.service --karg systemd.mask=oni-firewall.service "$IMAGE" || exit 1
# Wait up to 10 minutes for the VM to boot and answer over SSH
up=0
for i in $(seq 60); do
  if timeout 30 bcvk ephemeral ssh "$NAME" true 2>/dev/null; then up=1; break; fi
  sleep 10
done
if [ "$up" = 1 ]; then
  echo "VM is up after about $((i * 10)) s"
  # Time limits: a hung SSH session would hold the runner until the job's own limit
  timeout 900 bcvk ephemeral ssh "$NAME" 'sleep 45; /usr/libexec/oni-blue/self-test --ephemeral' | tee "$DIR/self-test.txt" || true
  timeout 120 bcvk ephemeral ssh "$NAME" 'journalctl -b --no-pager -u greenboot-healthcheck | tail -40; systemctl --failed --no-pager' > "$DIR/greenboot.txt" 2>&1 || true
else
  echo "VM never answered over SSH" | tee "$DIR/self-test.txt"
fi
echo "::group::VM console of $IMAGE (last 150 lines)"
podman logs "$NAME" 2>&1 | tail -150 | tee "$DIR/console.txt"
echo "::endgroup::"
podman rm -f "$NAME" >/dev/null 2>&1 || true
grep -q '^RESULT: .* 0 failed' "$DIR/self-test.txt"
