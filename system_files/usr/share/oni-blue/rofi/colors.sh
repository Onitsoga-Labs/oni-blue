# Shared wallpaper colors for Oni Blue rofi dialogs, read from DMS.
# Usage: source /usr/share/oni-blue/rofi/colors.sh
# Gives: BG BG_CONTAINER BG_HIGH FG PRIMARY OUTLINE DIM ERROR, and
#        hex_rgba "#RRGGBB" 0.5  ->  "rgba(R,G,B,0.5)"

_cache="${XDG_CACHE_HOME:-$HOME/.cache}"
_state="${XDG_STATE_HOME:-$HOME/.local/state}"
COLORS_JSON=""
for f in "$_cache/dms/dms-colors.json" "$_cache/DankMaterialShell/dms-colors.json"; do
    [[ -f "$f" ]] && { COLORS_JSON="$f"; break; }
done
SESSION_JSON=""
for f in "$_state/dms/session.json" "$_state/DankMaterialShell/session.json"; do
    [[ -f "$f" ]] && { SESSION_JSON="$f"; break; }
done

_mode=dark
if [[ -n "$SESSION_JSON" ]] && [[ "$(jq -r '.isLightMode // false' "$SESSION_JSON" 2>/dev/null)" == true ]]; then
    _mode=light
fi

_c() { jq -r ".colors.${_mode}.$1" "$COLORS_JSON"; }

if [[ -n "$COLORS_JSON" ]] && jq -e ".colors.${_mode}.surface" "$COLORS_JSON" >/dev/null 2>&1; then
    BG=$(_c surface)
    BG_CONTAINER=$(_c surface_container)
    BG_HIGH=$(_c surface_container_high)
    FG=$(_c on_surface)
    PRIMARY=$(_c primary)
    OUTLINE=$(_c outline_variant)
    DIM=$(_c outline)
    ERROR=$(_c error)
else
    # Before DMS has generated colors (first login): neutral dark fallback.
    BG="#13121c"; BG_CONTAINER="#1f1f29"; BG_HIGH="#2a2934"
    FG="#e4e0ef"; PRIMARY="#82cfff"; OUTLINE="#464559"
    DIM="#908f9a"; ERROR="#ffb4ab"
fi

# Rofi on Wayland needs rgba() for see-through surfaces.
hex_rgba() {
    local hex="${1#\#}"
    printf "rgba(%d,%d,%d,%s)" "0x${hex:0:2}" "0x${hex:2:2}" "0x${hex:4:2}" "$2"
}
