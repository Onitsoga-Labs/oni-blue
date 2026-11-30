-- Oni Blue window rules (Hyprland Lua). Ships with the OS and updates with it.

shell_app_class = shell_app_class or "^(dev\\.duxlabs\\.shell|com\\.danklinux\\.dms)$"

-- Window opacity and blur are DMS's (Settings → Hyprland → Window opacity, and
-- Theme → Surfaces → Background blur). No rule here changes a window's opacity or
-- blur, so DMS's settings always take effect. The old frosted-glass rules are in
-- docs/MAINTAINING.md → "Frosted glass (handed to DMS)".

-- Windows games and apps (Proton, Wine): tiled
for _, class in ipairs({ "^(.*\\.exe.*)$", "^(wine.*)$", "^(explorer\\.exe.*)$" }) do
    hl.window_rule({ match = { class = class }, tile = true })
end

-- Celluloid (video player) asks to open maximized; open it as a normal window.
-- Fullscreen (F or double-click) still works.
hl.window_rule({ match = { class = "^(io\\.github\\.celluloid_player\\.Celluloid)$" }, suppress_event = "maximize" })

-- The Android apps window (Quickshell) floats in the middle, like a settings window
hl.window_rule({ name = "oni-android-app", match = { title = "^(Android apps)$", class = "^(org\\.quickshell)$" }, float = true, center = true })

-- Browser web apps tile like normal windows
hl.window_rule({ match = { class = "^(chrome-.*)$" }, tile = true })

-- Rofi dialogs (quit confirm): frosted
hl.layer_rule({ match = { namespace = "rofi" }, blur = true, ignore_alpha = 0.05 })

-- Wisp and the color picker (DMS plugins) and the browser picker ask for their own
-- blur, the way DMS's popups do, and only when DMS's Background blur is on. Here:
-- no Hyprland fade on top of their own animation.
hl.layer_rule({ match = { namespace = "oni-wisp" }, no_anim = true })
hl.layer_rule({ match = { namespace = "oni-color-picker" }, no_anim = true })
