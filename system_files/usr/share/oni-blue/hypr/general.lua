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
    -- Float or tile again (owner, 2026-12-01). Centered, so a window that floats never
    -- lands under the DMS bar where it can't be grabbed (why it was left out before).
    float = "hyprctl eval 'hl.dispatch(hl.dsp.window.float({ action = \"toggle\" })); hl.dispatch(hl.dsp.window.center())'"
}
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
-- Button look, by action (the saved icon letter only says which action): a bare thin
-- Phosphor glyph (Phosphor-Thin; our hyprbars patch 3 draws it big and centered), no
-- shape behind it (owner, 2026-12-01). At rest it is DMS's text color; under the
-- cursor it turns the button's DMS color, and a darker shade while held (patch 4).
-- Unfocused windows dim it. Glyphs, as UTF-8 bytes (Phosphor's codes): x U+E4F6,
-- square U+E45E, browsers (two windows) U+E0F6, corners-out U+E1D0.
local _hb_style = {
    close      = { color = "error",     fallback = "ee635e", icon = "\238\147\182" },
    maximize   = { color = "primary",   fallback = "4f8df5", icon = "\238\145\158" },  -- Onibi blue
    float      = { color = "tertiary",  fallback = "f3ece0", icon = "\238\131\182" },  -- cream
    fullscreen = { color = "secondary", fallback = "8fa8d8", icon = "\238\135\144" }
}
local function _hb_add(action)
    local st = _hb_style[action]
    if not st then return end
    local hover = _hb_on(_hb_bar, _hb_pal[st.color] or st.fallback, 3)
    hl.plugin.hyprbars.add_button({ bg_color = "rgb(" .. hover .. ")", fg_color = "rgb(" .. _hb_text .. ")", size = 22, icon = st.icon, action = _hb_btn_actions[action] })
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
        -- Right to left: close, maximize, float (owner, 2026-12-01)
        _hb_add("close")
        _hb_add("maximize")
        _hb_add("float")
    end
end

-- Title bars are AUTO: our hyprbars build (build-hyprbars.sh) gives a bar only to
-- windows that don't draw their own, decided per window from what the app asks
-- for (xdg-decoration). So a browser's main window has none, but its profile
-- picker gets one. Per app: DMS → Title bars (a dash tab), or `hyprbars-toggle`.
--
-- Who gets a bar, in this order (Hyprland applies rules in order; a later one wins):
--   1. All windows → "On for all" (hyprbars-style.txt all=1): a bar on every window.
--   2. Our defaults, /usr/share/oni-blue/hypr/hyprbars-defaults.txt: DMS's own windows
--      and our Quickshell windows (Wallpapers, Security: their own buttons) none, Ghostty a bar.
--   3. DMS Settings → Theme → Title bars off: DMS leaves its own windows (Settings and
--      the like) to the compositor, so they get ours. Read from DMS, never written.
--   4. Your choices, ~/.config/hypr/hyprbars-user.txt: per app, then per window title.
--      Lines are class<TAB>bar|nobar, with an optional third column: an exact title.
-- All in ONE hyprctl eval, so that order holds (separate exec_cmds run in parallel).
-- hyprbars-toggle runs `hyprctl reload` after a change, so this file builds them again.
local function _hb_rows(path)
    local rows, f = {}, io.open(path, "r")
    if not f then return rows end
    for raw in f:lines() do  -- Lua 5.5: a loop variable can't be reassigned
        local line = raw:gsub("\r$", "")
        if line ~= "" and line:sub(1, 1) ~= "#" then
            local a, mode, rest = line:match("^([^\t]+)\t(%a+)(.*)$")
            if a and (mode == "bar" or mode == "nobar") then
                local title = rest:match("^\t([^\t]*)") or ""
                rows[#rows + 1] = { a = a, bar = (mode == "bar"), title = title }
            end
        end
    end
    f:close()
    return rows
end
-- A saved name as a whole-name regex. Only regex characters get a backslash: Hyprland's
-- regex engine (RE2) refuses some escapes, such as "\_", and UTF-8 must stay as it is.
local function _hb_exact(s)
    return "^(" .. s:gsub("[%^%$%(%)%.%[%]%*%+%?%{%}|\\]", "\\%0") .. ")$"
end
local _hb_style_txt = ""
do
    local sf = io.open(_hb_cfg() .. "/hypr/hyprbars-style.txt", "r")
    if sf then _hb_style_txt = sf:read("*a") or ""; sf:close() end
end
local function _hb_style_get(key, def)
    local v = nil
    for k, val in _hb_style_txt:gmatch("([%w_]+)=([%w_]+)") do
        if k == key then v = val end
    end
    return v or def
end
local _hb_enabled = _hb_style_get("enabled", "1") ~= "0"
local _hb_rules = {}
local function _hb_rule(name, class_re, title_re, bar)
    local match = string.format("class = %q", class_re)
    if title_re then match = match .. string.format(", title = %q", title_re) end
    _hb_rules[#_hb_rules + 1] = string.format('hl.window_rule({ name = %q, match = { %s }, ["hyprbars:no_bar"] = %s })',
        name, match, bar and "false" or "true")
end
if _hb_style_get("all", "0") == "1" then
    _hb_rule("hyprbars-all", ".*", nil, true)
end
for i, r in ipairs(_hb_rows("/usr/share/oni-blue/hypr/hyprbars-defaults.txt")) do
    _hb_rule("hyprbars-default-" .. i, "^(" .. r.a .. ")$", r.title ~= "" and ("^(" .. r.title .. ")$") or nil, r.bar)
end
do
    local sf = io.open(_hb_cfg() .. "/dms/settings.json", "r")
    local st = sf and sf:read("*a") or ""
    if sf then sf:close() end
    if st:match('"floatingWindowTitleBars"%s*:%s*false') then
        _hb_rule("hyprbars-dms-own", shell_app_class, nil, true)
    end
end
local _hb_mine = _hb_rows(_hb_cfg() .. "/hypr/hyprbars-user.txt")
for pass = 1, 2 do  -- whole apps first, then single titles, so a title wins
    for i, r in ipairs(_hb_mine) do
        if (pass == 1) == (r.title == "") then
            _hb_rule("hyprbars-user-" .. pass .. "-" .. i, _hb_exact(r.a), r.title ~= "" and _hb_exact(r.title) or nil, r.bar)
        end
    end
end
if #_hb_rules > 0 then
    local code = table.concat(_hb_rules, "; ")
    hl.exec_cmd("hyprctl eval '" .. code:gsub("'", "'\\''") .. "'")
end

-- Bar style: 30px, Inter 14, opaque, in DMS's colors (above). Height is bumped twice so
-- title text redraws. Unfocused windows' buttons take DMS's outline color, as their borders do.
-- Off for all windows (hyprbars-style.txt enabled=0) is yours too. Buttons always sit on
-- the right (owner, 2026-12-03); an old side=left line in that file is ignored.
hl.exec_cmd([[hyprctl eval 'hl.config({ plugin = { hyprbars = { enabled = ]] .. tostring(_hb_enabled) .. [[, bar_height = 31, bar_color = "rgb(]] .. _hb_bar .. [[)", bar_blur = false, bar_text_font = "Inter", bar_text_size = 14, bar_text_align = "left", bar_title_enabled = true, bar_buttons_alignment = "right", bar_precedence_over_border = false, bar_part_of_window = true, bar_padding = 14, bar_button_padding = 6, icon_on_hover = false, ["col.text"] = "rgb(]] .. _hb_text .. [[)" } } })']])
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
-- If DMS stops while the screen is locked (a crash, a restart), the screen stays locked
-- behind Hyprland's "lockscreen app died" page. This lets the next DMS take the lock
-- back (oni-dms-relock.service asks it to), so you unlock with your password as usual.
-- The screen never unlocks on its own. docs/MAINTAINING.md -> Sleep and battery.
pcall(hl.config, { misc = { allow_session_lock_restore = true } })
-- An app that asks to come forward with a valid activation token (Wayland's proof that you
-- just used it, xdg-activation) gets focus, even on another workspace: a notification
-- button like Open takes you to the app. Hyprland's default only marks it urgent, so those
-- buttons seemed to do nothing (owner, 2026-12-15). The oniNotifyFocus plugin covers apps
-- that can't show a token. A request without a
-- valid token stays urgent-only, so apps can't steal focus; X11 apps send no token at all,
-- so rules.lua keeps them out. docs/MAINTAINING.md -> Notifications.
pcall(hl.config, { misc = { focus_on_activate = true } })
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

-- Dictation (Voxtype) types its text through wtype, a virtual keyboard that gives each
-- new letter a low key number. Hyprland reads shortcuts with the real keyboard's layout,
-- so with Alt still held from Alt+Space the 15th new letter (key 15, Tab) was Alt+Tab and
-- moved the text to another window. While it types, /usr/libexec/oni-blue/dictation puts
-- Hyprland in this submap, where no other shortcut runs, and takes it out afterwards (or
-- after 60 s). A submap needs one bind to exist: Super+Alt+F12 leaves it by hand.
pcall(hl.define_submap, "oni-dictation", function()
    hl.bind("SUPER + ALT + F12", hl.dsp.submap("reset"))
end)

-- Alt+Space for accounts made before dictation existed: their dms/binds.lua (copied from
-- /etc/skel when the account was made) has no Alt+Space line, so the key did nothing.
-- Bound here only while none of the account's files has an "ALT + SPACE" bind: once one
-- does (dictation adds the line when it's turned on, the person changes the key in DMS
-- Settings → Keybinds, or binds it in their own hyprland.lua), theirs is the only one.
-- Binds on one key add up, so a second here would run both. Same files as dictation's add_key.
do
    local function has_alt_space(path)
        local f = io.open(path, "r")
        if not f then return false end
        local t = (f:read("*a") or ""):upper()
        f:close()
        return t:find('"ALT%s*%+%s*SPACE"') ~= nil
    end
    local hypr = _hb_cfg() .. "/hypr/"
    if not has_alt_space(hypr .. "dms/binds.lua") and not has_alt_space(hypr .. "dms/binds-user.lua")
        and not has_alt_space(hypr .. "hyprland.lua") then
        pcall(hl.bind, "ALT + SPACE", hl.dsp.exec_cmd("/usr/libexec/oni-blue/dictation toggle"),
            { description = "Dictation (talk to type)" })
    end
end
