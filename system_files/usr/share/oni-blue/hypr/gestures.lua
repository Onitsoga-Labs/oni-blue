-- Touchpad gestures, chosen in DMS Settings → Plugins → Gestures (our oniGestures
-- plugin, /etc/xdg/quickshell/dms-plugins/oniGestures). DMS saves the choices in
-- ~/.config/dms/plugin_settings.json; this file only reads them. The plugin runs
-- `hyprctl reload` after a change, so a new choice works at once. Loaded from
-- general.lua, before DMS's files.
--
-- Who decides:
--   * No "oniGestures" entry in plugin_settings.json (accounts made before the
--     plugin, until the person switches it on): this file does nothing, and the
--     hl.gesture lines Oni Blue put in ~/.config/hypr/dms/binds.lua work as before.
--   * Plugin on: its choices (Oni Blue's defaults for anything not changed).
--     Plugin off: Oni Blue's defaults.
--   * Either way the plugin owns 3- and 4-finger gestures: hl.gesture lines for
--     them in dms/binds.lua (DMS's file; older accounts have our old copies there)
--     are skipped. Lines the person writes anywhere else (binds-user.lua,
--     hyprland.lua) win: they replace the plugin's gesture for that swipe.
--
-- Defaults match GesturesSettings.qml and a Mac trackpad: 3 fingers sideways
-- switch desktops (Spaces), up opens the overview (Mission Control), down closes
-- it; thumb + 3 fingers pinch in shows all apps (Launchpad), spread out shows an
-- empty desktop (as Super+D), or closes the overview when it's open. The Presets app can
-- set a whole style at once (Windows: three fingers sideways switch desktops, down shows
-- the desktop or leaves the overview; four sideways switch apps, owner 2026-12-03).

if type(hl) ~= "table" or type(hl.gesture) ~= "function" then return end

-- Touchscreens and tablets mirror the touchpad (owner, 2026-12-04). hyprgrass (built into
-- the image for this Hyprland) turns a 3- or 4-finger swipe or pinch on the screen into the
-- same touchpad gesture, so the screen does whatever the touchpad does: this file's
-- choices, Your Style, or your own hl.gesture lines. One and two fingers stay the app's
-- (tap, scroll, zoom). Your own hl.plugin.hyprgrass.gesture lines in hyprland.lua load
-- later and win (action = "unset" turns one off).
pcall(hl.plugin.load, "/usr/lib64/hyprland/plugins/libhyprgrass.so")
local hg = hl.plugin and hl.plugin.hyprgrass
if hg and hg.gesture then
    for _, n in ipairs({ 3, 4 }) do
        pcall(hg.gesture, { pattern = { kind = "swipe", fingers = n, direction = "swipe" }, action = "emulate_touchpad" })
        pcall(hg.gesture, { pattern = { kind = "pinch", fingers = n, direction = "pinch" }, action = "emulate_touchpad" })
    end
end

local DEFAULTS = {
    swipe3h = "desktops", swipe3up = "overview", swipe3down = "closeOverview",
    pinchIn = "launcher", pinchOut = "desktop",
    swipe4h = "off", swipe4up = "off", swipe4down = "off",
    drag3 = false, distance = 300, createNew = true,
}

local function config_dir()
    local x = os.getenv("XDG_CONFIG_HOME")
    if not x or x == "" then x = (os.getenv("HOME") or "") .. "/.config" end
    return x
end

-- The plugin's saved values: a flat JSON object of strings, numbers and booleans,
-- written by DMS. nil when there's no entry for the plugin.
local function saved()
    local f = io.open(config_dir() .. "/dms/plugin_settings.json", "r")
    if not f then return nil end
    local text = f:read("*a") or ""
    f:close()
    local block = text:match('"oniGestures"%s*:%s*(%b{})')
    if not block then return nil end
    local v = {}
    for k, raw in block:gmatch('"([%w_]+)"%s*:%s*([^,}\r\n]+)') do
        raw = raw:gsub("%s+$", "")
        if raw:sub(1, 1) == '"' then v[k] = raw:match('^"(.-)"$')
        elseif raw == "true" then v[k] = true
        elseif raw == "false" then v[k] = false
        else v[k] = tonumber(raw) end
    end
    return v
end

local data = saved()
if not data then return end

local s = {}
for k, d in pairs(DEFAULTS) do
    local x = data[k]
    if data.enabled ~= true or x == nil or type(x) ~= type(d) then x = d end
    s[k] = x
end

local function run(cmd) return function() hl.exec_cmd(cmd) end end
local ACTIONS = {
    desktops      = "workspace",
    overview      = run("dms ipc call hypr openOverview"),
    closeOverview = run("dms ipc call hypr closeOverview"),
    launcher      = run("oni-launcher open"),
    -- An empty desktop; with DMS's overview open, close it instead (as Windows does:
    -- three fingers down leave Task View). The overview is its layer while it's open.
    desktop       = run([[if hyprctl layers -j | grep -q '"dms:workspace-overview"'; then dms ipc call hypr closeOverview; else hyprctl eval 'hl.dispatch(hl.dsp.focus({ workspace = "empty" }))'; fi]]),
    fullscreen    = "fullscreen",
    -- Like Windows: three fingers left or right switch apps, as Alt+Tab does
    switchApps    = "switchApps",
}
local function cycle(nextOne)
    return function()
        hl.dispatch(nextOne and hl.dsp.window.cycle_next() or hl.dsp.window.cycle_next({ next = false }))
    end
end

-- Which way a direction goes, to tell when two gestures would cover the same swipe
local AXES = {
    left = { l = true }, right = { r = true }, horizontal = { l = true, r = true },
    up = { u = true }, down = { d = true }, vertical = { u = true, d = true },
    swipe = { l = true, r = true, u = true, d = true },
    pinchin = { i = true }, pinchout = { o = true }, pinch = { i = true, o = true },
}
local function overlap(a, b)
    for k in pairs(AXES[a] or {}) do
        if (AXES[b] or {})[k] then return true end
    end
    return false
end

local gesture = hl.gesture
local ours = {}

local function add(fingers, direction, choice)
    local action = ACTIONS[choice]
    if not action then return end                              -- "off" or unknown
    if action == "workspace" and direction ~= "horizontal" then return end
    if action == "switchApps" then
        if direction ~= "horizontal" then return end
        for _, d in ipairs({ { "left", false }, { "right", true } }) do
            if pcall(gesture, { fingers = fingers, direction = d[1], action = cycle(d[2]) }) then
                ours[#ours + 1] = { fingers = fingers, direction = d[1] }
            end
        end
        return
    end
    if pcall(gesture, { fingers = fingers, direction = direction, action = action }) then
        ours[#ours + 1] = { fingers = fingers, direction = direction }
    end
end

-- Three-finger drag takes three fingers, so the three-finger swipes move to four,
-- as on a Mac, and the four-finger ones aren't used.
local f = s.drag3 and 4 or 3
add(f, "horizontal", s.swipe3h)
add(f, "up", s.swipe3up)
add(f, "down", s.swipe3down)
if not s.drag3 then
    add(4, "horizontal", s.swipe4h)
    add(4, "up", s.swipe4up)
    add(4, "down", s.swipe4down)
end
add(4, "pinchin", s.pinchIn)
add(4, "pinchout", s.pinchOut)

local distance = math.floor(math.max(100, math.min(600, s.distance)))
pcall(hl.config, { gestures = {
    workspace_swipe_distance = distance,
    workspace_swipe_create_new = s.createNew,
} })
if s.drag3 then pcall(hl.config, { input = { touchpad = { drag_3fg = 1 } } }) end

hl.gesture = function(t)
    if type(t) ~= "table" then return gesture(t) end
    local plain = (t.mods == nil or t.mods == "")
    if plain and (t.fingers == 3 or t.fingers == 4) then
        -- Who called: level 2 is the file with the hl.gesture line (not through
        -- pcall, which would add a level)
        local info = type(debug) == "table" and type(debug.getinfo) == "function"
            and debug.getinfo(2, "S") or nil
        local src = info and info.source or ""
        if src:sub(-13) == "dms/binds.lua" then return end      -- the plugin owns these
    end
    if plain then
        for i = #ours, 1, -1 do
            local g = ours[i]
            if g.fingers == t.fingers and overlap(g.direction, t.direction) then
                pcall(gesture, { fingers = g.fingers, direction = g.direction, action = "unset" })
                table.remove(ours, i)
            end
        end
    end
    return gesture(t)
end
