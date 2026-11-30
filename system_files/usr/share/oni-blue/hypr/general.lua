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
    fullscreen = "hyprctl eval 'hl.dispatch(hl.dsp.window.fullscreen({ mode = \"fullscreen\", action = \"toggle\" }))'"
}
-- No float button (owner, 2026-11-29): it dropped windows where they couldn't be
-- grabbed, such as under the DMS bar. A saved "float" line is skipped.
-- Colors follow DMS's theme (the wallpaper and light or dark), like GTK apps' own
-- header bars: the bar is DMS's surface_container, its title on_surface, and each
-- button a DMS color (primary, error, tertiary) with its "on" color for the glyph.
-- Read from ~/.cache/dms/dms-colors.json, the whole palette DMS writes just before
-- ~/.config/hypr/dms/colors.lua; Hyprland reloads when that one changes, and this runs
-- again. Only read, never written. Older DMS without the JSON: colors.lua's border
-- colors. Before DMS has written either (a new account's first seconds): our own.
local function _hb_dms_palette()
    local p = {}
    local f = io.open(_hb_cfg() .. "/hypr/dms/colors.lua", "r")
    if f then
        local t = f:read("*a") or ""
        f:close()
        p.primary  = t:match('%f[%w_]active_border%s*=%s*"rgb%((%x%x%x%x%x%x)%)"')
        p.outline  = t:match('%f[%w_]inactive_border%s*=%s*"rgb%((%x%x%x%x%x%x)%)"')
        p.error    = t:match('border_locked_active%s*=%s*"rgb%((%x%x%x%x%x%x)%)"')
        p.tertiary = t:match('aurora%.color2"%s*,%s*"rgba%((%x%x%x%x%x%x)')
    end
    local cache = os.getenv("XDG_CACHE_HOME")
    if not cache or cache == "" then cache = (os.getenv("HOME") or "") .. "/.cache" end
    local j = io.open(cache .. "/dms/dms-colors.json", "r")
    if j then
        local t = j:read("*a") or ""
        j:close()
        local mode = (t:match('"mode"%s*:%s*"(%a+)"') == "light") and "light" or "dark"
        local all = t:match('"colors"%s*:%s*(%b{})')
        local block = all and all:match('"' .. mode .. '"%s*:%s*(%b{})')
        if block then
            for k, v in block:gmatch('"([%w_]+)"%s*:%s*"#(%x%x%x%x%x%x)"') do p[k] = v:lower() end
        end
    end
    return p
end
local _hb_pal = _hb_dms_palette()
-- Contrast (WCAG): text and glyphs need 4.5:1, a button against the bar 3:1. DMS's
-- Material colors meet that by design; if a pair ever doesn't, night or cream is used,
-- whichever reads better, so the bar is always readable.
local function _hb_lum(hex)
    local function ch(i)
        local c = tonumber(hex:sub(i, i + 1), 16) / 255
        return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4
    end
    return 0.2126 * ch(1) + 0.7152 * ch(3) + 0.0722 * ch(5)
end
local function _hb_contrast(a, b)
    local la, lb = _hb_lum(a), _hb_lum(b)
    if la < lb then la, lb = lb, la end
    return (la + 0.05) / (lb + 0.05)
end
local function _hb_on(bg, want, min)
    if want and _hb_contrast(bg, want) >= min then return want end
    return (_hb_contrast(bg, "0a1020") >= _hb_contrast(bg, "f3ece0")) and "0a1020" or "f3ece0"
end
local _hb_bar  = _hb_pal.surface_container or "1c1c1c"
local _hb_text = _hb_on(_hb_bar, _hb_pal.on_surface or "e8e8e8", 4.5)
local _hb_idle = _hb_on(_hb_bar, _hb_pal.outline or "8a8f98", 3)   -- unfocused windows' buttons
-- Button look, by action (the saved icon letter only says which action): squircles
-- (our hyprbars patch 4) with a bold Phosphor glyph (Phosphor-Bold font; our hyprbars patch 3 draws it big
-- and centered) that shows while the cursor is near them. Our patch 2 lights a button
-- on hover and presses it in while held. Glyphs, as UTF-8 bytes (Phosphor's codes):
-- x U+E4F6, plus U+E3D4, corners-out U+E1D0.
local _hb_style = {
    close      = { color = "error",    fallback = "ee635e", icon = "\238\147\182" },
    maximize   = { color = "primary",  fallback = "4f8df5", icon = "\238\143\148" },  -- Onibi blue
    fullscreen = { color = "tertiary", fallback = "f3ece0", icon = "\238\135\144" }   -- cream
}
local function _hb_add(action)
    local st = _hb_style[action]
    if not st then return end
    local bg = _hb_pal[st.color] or st.fallback
    if _hb_contrast(_hb_bar, bg) < 3 then bg = _hb_on(_hb_bar, nil, 3) end
    local fg = _hb_on(bg, _hb_pal["on_" .. st.color], 4.5)
    hl.plugin.hyprbars.add_button({ bg_color = "rgb(" .. bg .. ")", fg_color = "rgb(" .. fg .. ")", size = 16, icon = st.icon, action = _hb_btn_actions[action] })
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
        -- Right to left: close, maximize (owner, 2026-11-29)
        _hb_add("close")
        _hb_add("maximize")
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
-- Except when DMS Settings → Theme → Title bars is off: DMS then leaves its own
-- windows (Settings and the like) to the compositor, so they get ours. Read from DMS's
-- settings, never written. Takes effect when Hyprland next reloads.
do
    local sf = io.open(_hb_cfg() .. "/dms/settings.json", "r")
    local st = sf and sf:read("*a") or ""
    if sf then sf:close() end
    if st:match('"floatingWindowTitleBars"%s*:%s*false') then
        hl.exec_cmd("hyprctl eval 'hl.window_rule({ name = \"hyprbars-dms-own\", match = { class = \"" .. shell_app_class:gsub("\\", "\\\\") .. "\" }, [\"hyprbars:no_bar\"] = false })'")
    end
end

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

-- Bar style: 30px, Inter 14, opaque, in DMS's colors (above). Height is bumped twice so
-- title text redraws. Unfocused windows' buttons take DMS's outline color, as their borders do.
hl.exec_cmd([[hyprctl eval 'local en = true; local sf = io.open((os.getenv("HOME") or "") .. "/.config/hypr/hyprbars-style.txt"); if sf then local tx = sf:read("*a") or ""; sf:close(); if tx:find("enabled=0", 1, true) then en = false end end; hl.config({ plugin = { hyprbars = { enabled = en, bar_height = 31, bar_color = "rgb(]] .. _hb_bar .. [[)", bar_blur = false, bar_text_font = "Inter", bar_text_size = 14, bar_text_align = "left", bar_title_enabled = true, bar_buttons_alignment = "right", bar_precedence_over_border = false, bar_part_of_window = true, bar_padding = 14, bar_button_padding = 9, icon_on_hover = true, inactive_button_color = "rgb(]] .. _hb_idle .. [[)", ["col.text"] = "rgb(]] .. _hb_text .. [[)" } } })']])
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
-- Without a rule Hyprland guesses a scale (1.5x on many laptops). This holds until
-- you first save DMS Settings → Displays: DMS then writes dms/outputs.lua, which loads
-- after this file, with a rule per screen you set and its own one for any other
-- screen (scale "auto"), which replaces this one. DMS has no setting for that.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

-- ── Windows, layout ──
-- Window opacity and blur are DMS's: Settings → Hyprland → Window opacity, and
-- Settings → Theme → Surfaces → Background blur. DMS writes them in dms/layout.lua,
-- which loads after this file. We set none of them, so DMS is never overridden.
-- (Until 2026-11-29 we set our own frosted glass here; docs/MAINTAINING.md →
-- "Frosted glass (handed to DMS)" has the old values to bring it back.)
-- Resize on border is DMS's too (hyprlandResizeOnBorder, seeded in settings.json).
-- Num Lock at startup is DMS's: Settings → Keyboard (keyboardNumlock, seeded on).
-- Tiling layout too: Settings → Hyprland → Layout, seeded as Dwindle with preserve
-- split on, smart split off and force split Right. DMS writes those in dms/layout.lua,
-- which loads after this file. The three dwindle values below only matter while
-- DMS's Layout is Off (accounts made before 2026-11-29); precise_mouse_move has no
-- DMS setting, so it's ours.
hl.config({
    general = {
        hover_icon_on_border = true
    },
    binds = { disable_keybind_grabbing = true },
    dwindle = {
        preserve_split = true,
        smart_split = false,
        force_split = 2,
        precise_mouse_move = true
    },
    layout = { single_window_aspect_ratio = {16, 9} }
})

-- Squircle window corners (owner's call, 2026-11-29): 2 is a circle's curve, 4 a
-- squircle's. How round (the radius) stays DMS's: Settings → Theme → corner radius,
-- written as decoration rounding in dms/layout.lua. DMS never sets rounding_power, so
-- this holds; set your own in hyprland.lua to change it. The title bar buttons use 4 too.
pcall(hl.config, { decoration = { rounding_power = 4 } })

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
