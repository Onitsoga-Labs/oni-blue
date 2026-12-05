#!/usr/bin/env bash
# One-time: give GitHub the keys it uploads ISOs with (docs/WEBSITE.md). Owner only.
#
# First make the key in the Cloudflare dashboard (Onitsoga Labs account):
#   R2 object storage -> Manage API tokens -> Create API token
#   Permission: Object Read & Write. Only the bucket: oni-blue.
# Save the Access Key ID and the Secret Access Key in your password vault (Cloudflare
# shows the secret once), then run this and paste them. Each paste is shown with its
# middle hidden, and the pair is tried on the bucket before it's saved. Nothing is
# written to disk. Needs gh (logged in, admin on the repo).
set -euo pipefail
cd "$(dirname "$0")/.."

# The Claude app's terminal is a Flatpak sandbox with no gh: use the PC's own
if ! command -v gh >/dev/null && command -v flatpak-spawn >/dev/null; then
  gh() { flatpak-spawn --host sh -c 'cd "$0" && exec gh "$@"' "$PWD" "$@"; }
fi
# Before asking for any key: can we reach the repository's settings at all?
gh secret list >/dev/null || { echo "gh can't reach the repository from this terminal (installed and logged in?)." >&2; exit 1; }
account=$(gh variable get R2_ACCOUNT_ID 2>/dev/null) || {
  read -rp 'Cloudflare account ID: ' account
  gh variable set R2_ACCOUNT_ID --body "$account"
}

# Typing is hidden, so show what arrived, middle blanked: ask <variable> <name> <length>
ask() {
  local value shown
  while :; do
    read -rsp "$2 (paste, then Enter): " value; echo
    value="${value//[[:space:]]/}"
    shown=""
    [ "${#value}" -lt 16 ] || shown="${value:0:4}........${value: -4}  "
    echo "  Pasted: $shown(${#value} characters)"
    [ "${#value}" = "$3" ] && break
    echo "  It should be $3 characters. Paste again (Ctrl+Shift+V), or stop with Ctrl+C."
  done
  printf -v "$1" '%s' "$value"
}

# A wrong key would only show up after a long build, so try it on the bucket first.
# The key goes in on stdin, never on a command line.
try_key() {
  local on=()
  if ! command -v rclone >/dev/null && command -v flatpak-spawn >/dev/null; then on=(flatpak-spawn --host); fi
  printf '%s\n%s\n' "$id" "$secret" | "${on[@]}" sh -c '
    read -r RCLONE_CONFIG_R2_ACCESS_KEY_ID; read -r RCLONE_CONFIG_R2_SECRET_ACCESS_KEY
    command -v rclone >/dev/null || { echo "  No rclone here, so the key is not tried."; exit 0; }
    export RCLONE_CONFIG_R2_ACCESS_KEY_ID RCLONE_CONFIG_R2_SECRET_ACCESS_KEY
    export RCLONE_CONFIG=/dev/null RCLONE_CONFIG_R2_TYPE=s3 RCLONE_CONFIG_R2_PROVIDER=Cloudflare
    export RCLONE_CONFIG_R2_ENDPOINT="https://$0.r2.cloudflarestorage.com"
    rclone lsf r2:oni-blue --retries 1 --low-level-retries 1 --contimeout 15s --timeout 30s >/dev/null &&
      echo "  The bucket accepts this key."
  ' "$account"
}

while :; do
  ask id 'R2 Access Key ID' 32
  ask secret 'R2 Secret Access Key' 64
  echo "Trying the key on the bucket..."
  try_key && break
  echo "The bucket didn't accept it (reason above), so nothing was saved. Paste both again, or stop with Ctrl+C."
done
printf '%s' "$id" | gh secret set R2_ACCESS_KEY_ID
printf '%s' "$secret" | gh secret set R2_SECRET_ACCESS_KEY
echo "Done. The next build on main uploads its ISO."
