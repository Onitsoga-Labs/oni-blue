-- Oni Blue window rules (Hyprland Lua). Ships with the OS and updates with it.

shell_app_class = shell_app_class or "^(dev\\.duxlabs\\.shell|com\\.danklinux\\.dms)$"

-- Windows games and apps (Proton, Wine): opaque and tiled
for _, class in ipairs({ "^(.*\\.exe.*)$", "^(wine.*)$", "^(explorer\\.exe.*)$" }) do
    hl.window_rule({ match = { class = class }, opacity = "1.0 override 1.0 override", no_blur = true, tile = true })
end

-- Browser web apps tile like normal windows
hl.window_rule({ match = { class = "^(chrome-.*)$" }, tile = true })

-- Chrome: opaque (its own drawing fights frosted glass)
for _, class in ipairs({ "^(Google-chrome)$", "^(google-chrome)$" }) do
    hl.window_rule({ match = { class = class }, opacity = "1.0 override 1.0 override", no_blur = true })
end

-- DMS windows (Settings, etc.) keep their own glass, never the global opacity
hl.window_rule({ match = { class = shell_app_class }, opacity = "1.0 override 1.0 override" })

-- Menus and XWayland overlays
hl.window_rule({ match = { class = "^(popover|popup|dropdown-menu)$" }, opaque = true })
hl.window_rule({ match = { title = "^(Context Menu)$" }, opaque = true })
hl.window_rule({ match = { xwayland = true }, opaque = true })

-- Photos and video: always opaque
for _, class in ipairs({ "^(org\\.gnome\\.Loupe)$", "^(io\\.github\\.celluloid_player\\.Celluloid)$", "^(mpv)$", "^(vlc)$" }) do
    hl.window_rule({ match = { class = class }, opaque = true, no_blur = true })
end

-- Rofi dialogs (quit confirm): frosted
hl.layer_rule({ match = { namespace = "rofi" }, blur = true, ignore_alpha = 0.05 })

-- "Solid windows" mode, switched by the Window transparency button in the DMS bar.
-- Windows start FROSTED (glass); the button switches them to solid. The DMS bar keeps its own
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
