-- Oni Blue safe mode (/usr/libexec/oni-blue/safe-mode starts it): Oni Blue's defaults
-- only. Nothing from ~/.config/hypr is read; DMS starts with a new account's settings in
-- a folder that is gone at logout. A note says how to fix things or go back.
hl.config({
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        disable_xdg_env_checks = true
    }
})
hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE", "24")
hl.layer_rule({ match = { namespace = "dms" }, no_anim = true })

pcall(dofile, "/usr/share/oni-blue/hypr/general.lua")
pcall(dofile, "/usr/share/oni-blue/hypr/rules.lua")
-- A new account's keyboard shortcuts (Windows keys), from /etc/skel, not yours
pcall(dofile, "/etc/skel/.config/hypr/dms/binds.lua")
-- A terminal, whatever the files above hold
hl.bind("CTRL + ALT + T", hl.dsp.exec_cmd("ghostty"), { description = "Terminal" })

hl.on("hyprland.start", function()
    -- DMS from the dms package's own folder, as dms.service does (its drop-in)
    hl.exec_cmd("env DMS_SHELL_DIR=/usr/share/quickshell/dms QS_DISABLE_CRASH_HANDLER=1 dms run")
    hl.exec_cmd("/usr/libexec/oni-blue/safe-mode-note")
end)
