-- Oni Blue look and feel (Hyprland Lua). Ships with the OS and updates with it.
-- Loaded by ~/.config/hypr/hyprland.lua. Gaps, rounding and colors are NOT here:
-- DMS Settings owns those (dms/*.lua), so changes in Settings always win.

shell_app_class = shell_app_class or "^(dev\\.duxlabs\\.shell|com\\.danklinux\\.dms)$"

-- ── Title bars (hyprbars, built into the image for this Hyprland version) ──
-- Plugin MUST use hl.plugin.load. Bar style is applied by deferred eval below,
-- after the plugin registers its keys (setting them here spams "unknown key").
pcall(hl.plugin.load, "/usr/lib64/hyprland/plugins/libhyprbars.so")

-- Buttons: hyprbars clears them on every reload and this file runs again,
-- so add_button lives here. A user list (hyprbars-toggle) replaces the default.
-- The user's config folder (an empty XDG_CONFIG_HOME counts as unset, as the spec says)
local function _hb_cfg()
    local x = os.getenv("XDG_CONFIG_HOME")
    if not x or x == "" then x = (os.getenv("HOME") or "") .. "/.config" end
    return x
end
local _hb_buttons_user = _hb_cfg() .. "/hypr/hyprbars-buttons.txt"
local _hb_btn_actions = {
    close = "hyprctl eval 'hl.dispatch(hl.dsp.window.close())'",
    maximize = "hyprctl eval 'hl.dispatch(hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"toggle\" }))'",
    fullscreen = "hyprctl eval 'hl.dispatch(hl.dsp.window.fullscreen({ mode = \"fullscreen\", action = \"toggle\" }))'",
    float = "hyprctl eval 'hl.dispatch(hl.dsp.window.float({ action = \"toggle\" }))'"
}
-- Button colors follow DMS's theme, like the window borders: we read the colors DMS
-- writes for Hyprland (~/.config/hypr/dms/colors.lua: primary, outline, error,
-- tertiary of the current wallpaper and mode). Only read, never written. DMS rewrites
-- that file when the wallpaper or mode changes, Hyprland reloads, and this runs again.
-- Before DMS has written it (a new account's first seconds), our own colors.
local function _hb_dms_palette()
    local p = {}
    local f = io.open(_hb_cfg() .. "/hypr/dms/colors.lua", "r")
    if not f then return p end
    local t = f:read("*a") or ""
    f:close()
    p.primary  = t:match('%f[%w_]active_border%s*=%s*"rgb%((%x%x%x%x%x%x)%)"')
    p.outline  = t:match('%f[%w_]inactive_border%s*=%s*"rgb%((%x%x%x%x%x%x)%)"')
    p.error    = t:match('border_locked_active%s*=%s*"rgb%((%x%x%x%x%x%x)%)"')
    p.tertiary = t:match('aurora%.color2"%s*,%s*"rgba%((%x%x%x%x%x%x)')
    return p
end
local _hb_pal = _hb_dms_palette()
local function _hb_col(name, fallback)
    local hex = _hb_pal[name]
    return hex and ("rgb(" .. hex .. ")") or fallback, hex
end
-- Glyph: night on light buttons, cream on dark ones (light mode has darker colors)
local function _hb_glyph(hex)
    if not hex then return "rgba(0a1020d9)" end
    local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
    return (0.299 * r + 0.587 * g + 0.114 * b) > 140 and "rgba(0a1020d9)" or "rgba(f3ece0e6)"
end
-- Button look, by action (the saved icon letter only says which action):
-- soft round dots, a glyph that shows while the cursor is near them, and our
-- hyprbars patch lights a button on hover and presses it in while held.
local _hb_style = {
    close      = { color = "error",    fallback = "rgb(238,99,94)",   icon = "×" },
    maximize   = { color = "primary",  fallback = "rgb(79,141,245)",  icon = "+" },  -- Onibi blue
    fullscreen = { color = "tertiary", fallback = "rgb(243,236,224)", icon = "↗" },  -- cream
    float      = { color = "tertiary", fallback = "rgb(240,190,90)",  icon = "▢" }   -- float / back to the tiles
}
local function _hb_add(action)
    local st = _hb_style[action]
    if not st then return end
    local bg, hex = _hb_col(st.color, st.fallback)
    hl.plugin.hyprbars.add_button({ bg_color = bg, fg_color = _hb_glyph(hex), size = 14, icon = st.icon, action = _hb_btn_actions[action] })
end
if hl.plugin.hyprbars ~= nil and hl.plugin.hyprbars.add_button ~= nil then
    local f = io.open(_hb_buttons_user, "r")
    if f then
        for line in f:lines() do
            local icon, action = line:match("^([^#\t][^\t]*)\t([%a]+)%s*$")
            if icon and _hb_btn_actions[action] then _hb_add(action) end
        end
        f:close()
    else
        -- Right to left: close, maximize, float (owner, 2026-11-29)
        _hb_add("close")
        _hb_add("maximize")
        _hb_add("float")
    end
end

-- Title bars are AUTO: our hyprbars build (build-hyprbars.sh) gives a bar only to
-- windows that don't draw their own, decided per window from what the app asks
-- for (xdg-decoration). So a browser's main window has none, but its profile
-- picker gets one. Per-app Auto/On/Off: DMS → Title bars (or `hyprbars-toggle`).
-- Defaults that differ from Auto ship in /etc/skel/.config/hypr/hyprbars-user.txt
-- (Ghostty: On), so they show in that tab and can be changed.
local function no_bar(name, class_re)
    hl.exec_cmd("hyprctl eval 'hl.window_rule({ name = \"" .. name .. "\", match = { class = \"" .. class_re .. "\" }, [\"hyprbars:no_bar\"] = true })'")
end
-- DMS and the other Dux Labs apps (Files, Notepad) draw their own header but don't
-- say so to Hyprland, so Auto can't see it. Title Bars → On still overrides this.
no_bar("no-hyprbars-dms", [[^(dev\\.duxlabs\\..*|com\\.danklinux\\..*)$]])

-- Per-app overrides saved by hyprbars-toggle (~/.config/hypr/hyprbars-user.txt).
-- Applied after the lists above, so one app can force its bar back on.
-- Format: class<TAB>bar   or   class<TAB>nobar
local _hb_user = _hb_cfg() .. "/hypr/hyprbars-user.txt"
local _hb_f = io.open(_hb_user, "r")
if _hb_f then
    for line in _hb_f:lines() do
        local class, mode = line:match("^([^#\t][^\t]*)\t(nobar)%s*$")
        if not class then class, mode = line:match("^([^#\t][^\t]*)\t(bar)%s*$") end
        if class and mode then
            local rex = (class:gsub("([^%w])", "\\%1"):gsub("\\", "\\\\"))
            local name = "hyprbars-user-" .. class:gsub("[^%w]", "_")
            local flag = (mode == "nobar") and "true" or "false"
            hl.exec_cmd(string.format(
                [[hyprctl eval 'hyprbars_user = hyprbars_user or {}; if hyprbars_user["%s"] then hyprbars_user["%s"]:set_enabled(false) end; hyprbars_user["%s"] = hl.window_rule({ name = "%s", match = { class = "^(%s)$" }, ["hyprbars:no_bar"] = %s })']],
                name, name, name, name, rex, flag))
        end
    end
    _hb_f:close()
end

-- Bar style: 30px, Inter 14, opaque. Height is bumped twice so title text redraws.
-- Unfocused windows' buttons take DMS's outline color (as their borders do).
hl.exec_cmd([[hyprctl eval 'local en = true; local sf = io.open((os.getenv("HOME") or "") .. "/.config/hypr/hyprbars-style.txt"); if sf then local tx = sf:read("*a") or ""; sf:close(); if tx:find("enabled=0", 1, true) then en = false end end; hl.config({ plugin = { hyprbars = { enabled = en, bar_height = 31, bar_color = "rgb(28,28,28)", bar_blur = false, bar_text_font = "Inter", bar_text_size = 14, bar_text_align = "left", bar_title_enabled = true, bar_buttons_alignment = "right", bar_precedence_over_border = false, bar_part_of_window = true, bar_padding = 14, bar_button_padding = 9, icon_on_hover = true, inactive_button_color = "]] .. _hb_col("outline", "rgb(70,72,78)") .. [[", ["col.text"] = "rgb(232,232,232)" } } })']])
hl.exec_cmd([[hyprctl eval 'hl.config({ plugin = { hyprbars = { bar_height = 30 } } })']])

-- ── Wisp: tell the Wisp DMS plugin when a shortcut runs a command ──
-- Loads before DMS's binds files. Each exec shortcut writes one line to
-- $XDG_RUNTIME_DIR/oni-wisp (no new process), then runs as before; the plugin
-- shows "Opening …" until the window appears. Other shortcuts are untouched.
-- Turn the note off in DMS Settings → Plugins → Wisp.
if hl.dsp and hl.dsp.exec_cmd and not hl.__oni_wisp then
    hl.__oni_wisp = true
    local cmds = setmetatable({}, { __mode = "k" })
    local exec, bind = hl.dsp.exec_cmd, hl.bind
    local file = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/oni-wisp"
    local count = 0
    local ok = pcall(function()
        hl.dsp.exec_cmd = function(cmd, ...)
            local d = exec(cmd, ...)
            pcall(function() cmds[d] = cmd end)
            return d
        end
    end)
    if ok then
        hl.bind = function(keys, action, opts)
            local cmd = type(action) ~= "function" and cmds[action] or nil
            if not cmd then return bind(keys, action, opts) end
            local desc = ((opts and opts.description) or ""):gsub("[\t\n]", " ")
            return bind(keys, function()
                count = count + 1
                pcall(function()
                    local f = io.open(file, "w")
                    if f then
                        f:write(count, "\t", keys, "\t", desc, "\t", cmd, "\n")
                        f:close()
                    end
                end)
                hl.dispatch(action)
            end, opts)
        end
    end
end

-- ── Screens: 1x scale by default ──
-- Without a rule Hyprland guesses a scale (1.5x on many laptops). Any screen you
-- set in DMS Settings → Displays gets its own rule in dms/outputs.lua, which loads
-- after this file and wins.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

-- ── Windows, blur, layout ──
hl.config({
    general = {
        resize_on_border = true,       -- drag any edge to resize, like Windows
        extend_border_grab_area = 24,
        hover_icon_on_border = true
    },
    input = { numlock_by_default = true },
    binds = { disable_keybind_grabbing = true },
    decoration = {
        active_opacity = 0.75,         -- frosted glass; DMS "Window transparency" switches it off
        inactive_opacity = 0.70,
        fullscreen_opacity = 1.0,      -- fullscreen (games, video) always solid
        blur = {
            enabled = true,
            size = 10,
            passes = 3,
            new_optimizations = false, -- avoids flicker at the title bar seam
            xray = false,
            ignore_opacity = true,
            popups = true,
            noise = 0.02,
            contrast = 0.9,
            brightness = 0.95,
            vibrancy = 0.2,
            vibrancy_darkness = 0.3
        }
    },
    dwindle = {
        preserve_split = true,
        smart_split = false,
        force_split = 2,
        precise_mouse_move = true
    },
    layout = { single_window_aspect_ratio = {16, 9} }
})

-- Night, like the boot splash, for the moment before the wallpaper loads (not grey).
-- Its own call, so a problem here can't stop the rest of this file.
pcall(hl.config, { misc = { background_color = "rgb(10,16,32)" } })
-- No "Hyprland was updated" notice or donation pop-up: Oni Blue updates Hyprland for you
pcall(hl.config, { ecosystem = { no_update_news = true, no_donation_nag = true } })

-- ── Animations: smooth slide in/out ──
hl.curve("slideSmooth", { type = "bezier", points = {{0.25, 1.0}, {0.5, 1.0}} })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4, bezier = "slideSmooth", style = "slide bottom" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "slideSmooth", style = "slide top" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 3, bezier = "slideSmooth", style = "slide" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 3, bezier = "slideSmooth" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 2, bezier = "slideSmooth" })

-- Touchpad gestures: DMS Settings → Plugins → Gestures (see gestures.lua)
pcall(dofile, "/usr/share/oni-blue/hypr/gestures.lua")
