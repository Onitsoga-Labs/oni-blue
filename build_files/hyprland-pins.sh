# Hyprland and the title bars, pinned (owner, 2026-12-02: "Always pin Hyprland and the
# title bar stuff"). Sourced by build.sh, build-hyprbars.sh and the weekly reminder
# (.github/workflows/hyprland-pins.yml), which opens an issue when there is newer.
# Change them together: docs/MAINTAINING.md -> Title bars -> Updating the pins.

# Hyprland and the libraries it's built with, exact name-version-release from COPR
# nett00n/hyprland (same on x86 and ARM). The builder adds the -devel of each.
HYPR_RPMS=(
  hyprland-0.57.2-4.fc45
  aquamarine-0.16.0-2.fc45
  hyprutils-0.14.4-1.fc45
  hyprlang-0.6.8-18.fc45
  hyprgraphics-0.7.0-1.fc45
  hyprcursor-0.1.14-2.fc45
  hyprwire-0.3.1-18.fc45
)

# hyprbars source: the hyprland-plugins tag for Hyprland's minor (v<major>.<minor>.0)
# and the commit it points to (git ls-remote: the ^{} line). The commit is what's used.
HYPR_PLUGINS_TAG=v0.57.0
HYPR_PLUGINS_COMMIT=d2427d4d15b36df40468f5a58bbd67cdba19835d

# hyprgrass (touchscreen gestures): the commit its hyprpm.toml pins for this Hyprland
# (the "# v0.57.2" line in commit_pins), and the version it must say it was made for.
HYPRGRASS_COMMIT=50e166017adc294c0c780c123022deebe99a4b05
HYPRGRASS_FOR=0.57.2

# Stops the build with what to do when the COPR no longer has a pin (it prunes old builds)
hypr_pins_available() {
  local p
  for p in "$@"; do
    [ -n "$(dnf5 -q repoquery "$p" 2>/dev/null)" ] || {
      echo "FAIL: COPR nett00n/hyprland no longer offers $p. Update the pins in build_files/hyprland-pins.sh (docs/MAINTAINING.md -> Title bars -> Updating the pins)." >&2
      return 1
    }
  done
}
