# Oni Blue: the logo and system info when a terminal window opens (fastfetch).
# On by default; `ujust fastfetch off` (or the installer) turns it off for you
# (it creates ~/.config/oni-blue/fastfetch-off). Only in Ghostty, once per window.
status is-interactive; or exit
set -q ONI_FASTFETCH_SHOWN; and exit
test "$TERM_PROGRAM" = ghostty; or exit
test -e ~/.config/oni-blue/fastfetch-off; and exit
type -q fastfetch; or exit
set -gx ONI_FASTFETCH_SHOWN 1   # inherited: shells started inside this one stay quiet
fastfetch --logo-type kitty --logo /usr/share/oni-blue/fastfetch/logo.png --logo-width 28 --logo-height 14
