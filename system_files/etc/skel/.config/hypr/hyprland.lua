-- Your Hyprland config. Load order = ownership (later wins):
--   1. /usr/share/oni-blue/hypr  Oni Blue defaults: look, title bars and rules. They
--                                update with the OS, but anything you set wins over them
--   2. dms.* files               DMS Settings: colors, gaps, rounding, blur, monitors, cursor
--   3. this file                 your own changes go here
--   4. dms.binds(-user)          DMS Settings → Keybinds (editable there, must be last)
--   5. dms.windowrules           DMS Settings → Window rules

hl.config({
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        disable_xdg_env_checks = true -- uwsm sets the session environment
    }
})

-- Cursor (Bibata-Modern-Classic, size 24)
hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE", "24")

hl.layer_rule({ match = { namespace = "dms" }, no_anim = true })

-- Oni Blue defaults first (they update with the OS); DMS Settings and your own
-- lines below load after them, so your choices always win.
pcall(dofile, "/usr/share/oni-blue/hypr/general.lua")
pcall(dofile, "/usr/share/oni-blue/hypr/rules.lua")

-- Plain require lines: DMS Settings looks for exactly these. The files start
-- empty (from /etc/skel) and DMS fills them in.
require("dms.colors")
require("dms.outputs")
require("dms.layout")
require("dms.animations")
require("dms.cursor")
require("dms.input")


-- DMS itself starts as a systemd user service (dms.service), not from here.
hl.on("hyprland.start", function()
    hl.exec_cmd("uwsm app -- wl-paste --type text --watch cliphist store")
    hl.exec_cmd("uwsm app -- wl-paste --type image --watch cliphist store")
end)

-- Keyboard shortcuts live in dms/binds.lua (Windows-style; edit them in
-- DMS Settings → Keybinds). Super+/ shows them all.

require("dms.binds")
require("dms.binds-user")
require("dms.windowrules")
