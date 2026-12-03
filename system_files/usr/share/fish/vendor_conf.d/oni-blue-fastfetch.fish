# Oni Blue: the logo and system info when a terminal window opens (fastfetch).
# On by default; `ujust fastfetch off` (or the installer) turns it off for you
# (it creates ~/.config/oni-blue/fastfetch-off). Only in Ghostty, once per window.
status is-interactive; or exit
set -q ONI_FASTFETCH_SHOWN; and exit
test "$TERM_PROGRAM" = ghostty; or exit
test -e ~/.config/oni-blue/fastfetch-off; and exit
type -q fastfetch; or exit
set -gx ONI_FASTFETCH_SHOWN 1   # inherited: shells started inside this one stay quiet
# Text logo, not a kitty-protocol image: an image keeps its pixel size when you zoom and
# doesn't move when the window is resized, so it overlapped the text (owner, 2026-12-02)
# Under 80 columns the logo goes on top, so the text has the whole width (owner, 2026-12-03)
if test $COLUMNS -lt 80
    fastfetch --logo-position top
else
    fastfetch
end
