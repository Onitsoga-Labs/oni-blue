-- Oni Blue window rules (Hyprland Lua). Ships with the OS and updates with it.

shell_app_class = shell_app_class or "^(dev\\.duxlabs\\.shell|com\\.danklinux\\.dms)$"

-- Every window is frosted glass (see-through + blur), terminals too, switched by the
-- Window transparency button in DMS. Fullscreen windows (games, video) are always
-- solid (decoration.fullscreen_opacity = 1.0).

-- Windows games and apps (Proton, Wine): tiled
for _, class in ipairs({ "^(.*\\.exe.*)$", "^(wine.*)$", "^(explorer\\.exe.*)$" }) do
    hl.window_rule({ match = { class = class }, tile = true })
end

-- Celluloid (video player) asks to open maximized; open it as a normal window.
-- Fullscreen (F or double-click) still works.
hl.window_rule({ match = { class = "^(io\\.github\\.celluloid_player\\.Celluloid)$" }, suppress_event = "maximize" })

-- Browser web apps tile like normal windows
hl.window_rule({ match = { class = "^(chrome-.*)$" }, tile = true })

-- DMS windows (Settings, etc.) keep their own glass, never the global opacity
hl.window_rule({ match = { class = shell_app_class }, opacity = "1.0 override 1.0 override" })

-- Menus stay solid so their text is readable
hl.window_rule({ match = { class = "^(popover|popup|dropdown-menu)$" }, opaque = true })
hl.window_rule({ match = { title = "^(Context Menu)$" }, opaque = true })

-- Browser picker (Quickshell): Hyprland frosts its see-through panel; the clear
-- area around it (alpha 0) stays unblurred
hl.layer_rule({ match = { namespace = "oni-browser-picker" }, blur = true, ignore_alpha = 0.3 })

-- Rofi dialogs (quit confirm): frosted
hl.layer_rule({ match = { namespace = "rofi" }, blur = true, ignore_alpha = 0.05 })

-- Wisp (shortcut feedback, a DMS plugin): frost the pill only, and no Hyprland
-- fade on top of its own animation
hl.layer_rule({ match = { namespace = "oni-wisp" }, blur = true, ignore_alpha = 0.5, no_anim = true })
hl.layer_rule({ match = { namespace = "oni-color-picker" }, blur = true, ignore_alpha = 0.5, no_anim = true })

-- Glass mode, switched by the Window transparency button in the DMS bar:
-- frosted (default: every window, terminals too) or solid. The DMS bar keeps its own
-- glass either way (it's a layer, not a window). The choice survives a Hyprland reload.
local _opacity_stamp = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/window-opacity-mode"
local _solid = false
do
    local f = io.open(_opacity_stamp, "r")
    if f then _solid = (f:read("*l") == "solid"); f:close() end
end
session_solid_windows = hl.window_rule({
    name = "session-solid-windows",
    match = { class = "negative:" .. shell_app_class },
    opacity = "1.0 override 1.0 override",
    no_blur = true
})
session_solid_windows:set_enabled(_solid)
