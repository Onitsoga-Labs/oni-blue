#!/usr/bin/env bash
# Render the Oni Blue logo files into every place Fedora puts its own logo.
# Runs in a throwaway builder stage; the output tree is copied over the image root.
# Which file goes where follows branding/BRAND.md ("Which file do I use?"):
#   app icon (own night tile, any ground) .... About, menus, start-here, bootloader
#   comets mark (one color) .................. symbolic icon the theme recolors
#   solid comets (one color) ................. oni-blue-logo: the OS logo (os-release
#                                              LOGO=), which DMS tints in its small spots
#   white knockout ........................... dark grounds: boot splash, login screen
#   mark on light ............................ Fedora's "on light" logo slots
# Owner rule: full detail only, never the simplified oni-blue-small-* files. One
# owner-approved exception: the solid comets, for the OS logo in DMS's small spots.
# Fedora's wide wordmark slots get the square mark at the slot's height (48 px or more).
set -euo pipefail
L="$1"   # branding/logo
O="$2"   # output root
dnf5 -y install librsvg2-tools chafa >/dev/null

png() { # png <svg> <size> <dest>
  mkdir -p "$(dirname "$O$3")"
  rsvg-convert -w "$2" -h "$2" -o "$O$3" "$L/$1"
}
svg() { # svg <svg> <dest>
  install -D -m 0644 "$L/$1" "$O$2"
}

# --- hicolor icons: our own name, plus Fedora's names so nothing shows Fedora ---
for name in oni-blue fedora-logo-icon; do
  for s in 16 22 24 32 36 48 64 96 128 256 512; do png oni-blue-app-icon.svg $s /usr/share/icons/hicolor/${s}x${s}/apps/$name.png; done
  svg oni-blue-app-icon.svg /usr/share/icons/hicolor/scalable/apps/$name.svg
done
svg oni-blue-comets-black.svg /usr/share/icons/hicolor/symbolic/apps/oni-blue-symbolic.svg
# The OS logo (os-release LOGO=oni-blue-logo). Apps that show "the system's logo"
# look it up by this name, so they find ours on their own, with nothing patched.
svg oni-blue-comets-solid-white.svg /usr/share/icons/hicolor/scalable/apps/oni-blue-logo.svg
for s in 16 22 24 32 48 64 128 256; do png oni-blue-comets-solid-white.svg $s /usr/share/icons/hicolor/${s}x${s}/apps/oni-blue-logo.png; done
for s in 16 22 24 32 36 48 96 256; do png oni-blue-app-icon.svg $s /usr/share/icons/hicolor/${s}x${s}/places/start-here.png; done
svg oni-blue-app-icon.svg /usr/share/icons/hicolor/scalable/apps/start-here.svg
svg oni-blue-app-icon.svg /usr/share/icons/hicolor/scalable/places/start-here.svg

# Old Bluecurve theme (from fedora-logos): its menu icons are the Fedora logo
for s in 16 22 24 32 36 48 96 256; do
  for n in start-here kmenu gnome-main-menu icon-panel-menu; do png oni-blue-app-icon.svg $s /usr/share/icons/Bluecurve/${s}x${s}/apps/$n.png; done
done

# --- The full mark at its own path. The dock launcher uses the white knockout
# version, which DMS tints with the theme color (launcherLogoColorOverride) ---
svg oni-blue-mark-on-dark.svg  /usr/share/oni-blue/logo/oni-blue-mark-on-dark.svg
svg oni-blue-mark-on-light.svg /usr/share/oni-blue/logo/oni-blue-mark-on-light.svg
svg oni-blue-mark-white.svg    /usr/share/oni-blue/logo/oni-blue-mark-white.svg

# --- Fedora's logo files (same paths, our mark) ---
svg oni-blue-mark-on-dark.svg  /usr/share/fedora-logos/fedora_darkbackground.svg
svg oni-blue-mark-on-dark.svg  /usr/share/fedora-logos/fedora_logo_darkbackground.svg
svg oni-blue-mark-on-light.svg /usr/share/fedora-logos/fedora_lightbackground.svg
svg oni-blue-mark-on-light.svg /usr/share/fedora-logos/fedora_logo.svg
svg oni-blue-mark-white.svg    /usr/share/pixmaps/fedora_whitelogo.svg
svg oni-blue-app-icon.svg      /usr/share/pixmaps/fedora-logo-sprite.svg
png oni-blue-app-icon.svg      252 /usr/share/pixmaps/fedora-logo-sprite.png
png oni-blue-mark-white.svg    252 /usr/share/pixmaps/system-logo-white.png
png oni-blue-mark-on-light.svg 164 /usr/share/pixmaps/fedora-logo.png
png oni-blue-mark-on-light.svg 80  /usr/share/pixmaps/fedora_logo_med.png
png oni-blue-mark-white.svg    80  /usr/share/pixmaps/fedora_whitelogo_med.png
png oni-blue-mark-on-light.svg 48 /usr/share/pixmaps/fedora-logo-small.png
png oni-blue-app-icon.svg      128 /usr/share/pixmaps/bootloader/bootlogo_128.png
png oni-blue-app-icon.svg      256 /usr/share/pixmaps/bootloader/bootlogo_256.png
png oni-blue-app-icon.svg     32 /etc/favicon.png
# Boot splash watermark (night ground)
png oni-blue-mark-white.svg    96  /usr/share/plymouth/themes/spinner/watermark.png

# fastfetch: the mark on dark, for the terminal logo (Ghostty draws the picture)
png oni-blue-mark-on-dark.svg 512 /usr/share/oni-blue/fastfetch/logo.png
# and as text art (256 colors) for terminals that can't show pictures: fastfetch's own
# chafa mode needs the terminal's pixel size and falls back to Fedora's logo without it
chafa --format symbols --symbols block+border+space -c 256 --size 28x14 --bg 000000 \
      "$O/usr/share/oni-blue/fastfetch/logo.png" > "$O/usr/share/oni-blue/fastfetch/logo.txt"

# Account avatars (branding/avatars, copied to /avatars next to /logo): 512 px PNGs
# for the installer and first login to offer, plus their ordered list
for f in "$L"/../avatars/*.svg; do png "../avatars/$(basename "$f")" 512 "/usr/share/oni-blue/avatars/$(basename "$f" .svg).png"; done
install -D -m 0644 "$L/../avatars/avatars.json" "$O/usr/share/oni-blue/avatars/avatars.json"

# The logo files themselves, for anything else that wants them
for f in "$L"/oni-blue-*.svg; do svg "$(basename "$f")" "/usr/share/oni-blue/branding/$(basename "$f")"; done
find "$O" -type f | wc -l
