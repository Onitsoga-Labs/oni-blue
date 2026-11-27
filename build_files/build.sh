#!/usr/bin/env bash
set -euo pipefail

# --- Repos -------------------------------------------------------------
dnf5 -y install dnf5-plugins
dnf5 -y copr enable avengemedia/dms          # DankMaterialShell
dnf5 -y copr enable avengemedia/danklinux    # quickshell, dgop, etc.
dnf5 -y copr enable solopasha/hyprland       # Hyprland + ecosystem (drop if Fedora repos are enough)

# --- Packages ----------------------------------------------------------
mapfile -t PKGS < <(grep -vE '^\s*(#|$)' /ctx/packages.txt)
dnf5 -y install "${PKGS[@]}"

# --- Cleanup: keep COPRs disabled in the shipped image -----------------
for c in avengemedia/dms avengemedia/danklinux solopasha/hyprland; do
  dnf5 -y copr disable "$c" || true
done
dnf5 clean all

# --- Services ----------------------------------------------------------
systemctl enable podman.socket
