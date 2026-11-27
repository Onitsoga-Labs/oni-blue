#!/usr/bin/env bash
set -euo pipefail

# --- Repos -------------------------------------------------------------
dnf5 -y install dnf5-plugins
dnf5 -y copr enable duxlabs/dms           # Dux Modular Shell (DMS)
dnf5 -y copr enable duxlabs/dux-repo      # Quickshell >= 0.3 and other DMS deps
dnf5 -y copr enable nett00n/hyprland      # Hyprland (not in official Fedora repos)

# --- Packages ----------------------------------------------------------
mapfile -t PKGS < <(grep -vE '^\s*(#|$)' /ctx/packages.txt)
dnf5 -y install "${PKGS[@]}"

# --- Cleanup: keep COPRs disabled in the shipped image -----------------
for c in duxlabs/dms duxlabs/dux-repo nett00n/hyprland; do
  dnf5 -y copr disable "$c" || true
done
dnf5 clean all

# --- Services ----------------------------------------------------------
systemctl enable podman.socket
