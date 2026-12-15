-- Oni Blue window rules (Hyprland Lua). Ships with the OS and updates with it.

shell_app_class = shell_app_class or "^(dev\\.duxlabs\\.shell|com\\.danklinux\\.dms)$"

-- Window opacity and blur are DMS's (Settings → Hyprland → Window opacity, and
-- Theme → Surfaces → Background blur). No rule here changes a window's opacity or
-- blur, so DMS's settings always take effect; the one exception is games (oni-games,
-- below), which are always solid. The old frosted-glass rules are in
-- docs/MAINTAINING.md → "Frosted glass (handed to DMS)".

-- Windows games and apps (Proton, Wine): tiled
for _, class in ipairs({ "^(.*\\.exe.*)$", "^(wine.*)$", "^(explorer\\.exe.*)$" }) do
    hl.window_rule({ match = { class = class }, tile = true })
end

-- Celluloid (video player) asks to open maximized; open it as a normal window.
-- Fullscreen (F or double-click) still works.
hl.window_rule({ match = { class = "^(io\\.github\\.celluloid_player\\.Celluloid)$" }, suppress_event = "maximize" })

-- The Wallpapers app (Quickshell) floats in the middle, like a settings window
hl.window_rule({ name = "oni-wallpapers-app", match = { class = "^(com\\.onitsoga\\.OniBlue\\.Wallpapers)$" }, float = true, center = true })
-- The Security app too: a settings window, like DMS's own
hl.window_rule({ name = "oni-security-app", match = { class = "^(com\\.onitsoga\\.OniBlue\\.Security)$" }, float = true, center = true })
-- And AI Tools
hl.window_rule({ name = "oni-ai-tools-app", match = { class = "^(com\\.onitsoga\\.OniBlue\\.AiTools)$" }, float = true, center = true })
-- And System Packages (what was added with dnf)
hl.window_rule({ name = "oni-packages-app", match = { class = "^(com\\.onitsoga\\.OniBlue\\.Packages)$" }, float = true, center = true })
-- And Scheduled Tasks (commands at login, at start or on a schedule)
hl.window_rule({ name = "oni-tasks-app", match = { class = "^(com\\.onitsoga\\.OniBlue\\.Tasks)$" }, float = true, center = true })

-- Open and save dialogs (Dux Files' portal backend) float in the middle, like GTK's.
-- Dux Files doesn't link its dialog to the app's window, and the dialog has the same
-- class as the Files window, so the app's dialog title is what tells them apart
-- ("Open a PDF", "Save As", "Select Folder"). Files windows are titled by their folder.
-- Only checked when the window opens. A DMS window rule of yours loads later and wins.
hl.window_rule({
    name = "oni-file-dialogs",
    match = {
        class = "^(dev\\.duxlabs\\.files)$",
        title = "(?i)^(open|save|select|choose|pick|upload|file upload|import|export|insert|attach|add|browse|load|enter name)\\b.*$",
    },
    float = true,
    center = true,
})

-- A window that starts floating (opens floating, or is floated later) fits once inside
-- the free part of its screen: the monitor minus what the DMS bar reserves, on whatever
-- edge and at whatever size, minus a small gap, with room for its title bar. Only when it
-- doesn't fit already; then it's centered there. After that it's the person's: drag it
-- anywhere, make it bigger (owner, 2026-12-02; replaced a lasting max_size rule).
-- Monitor width/height are pixels (already rotated); window and reserved are logical.
local ONI_FIT_GAP, ONI_FIT_TITLE = 12, 30   -- title: hyprbars' bar_height in general.lua
local function oni_fit_floating(w)
    if not w or not w.floating or (w.fullscreen and w.fullscreen ~= 0) then return end
    local m = w.monitor
    if not m then return end
    local r, s = m.reserved or {}, (m.scale and m.scale > 0) and m.scale or 1
    local ax = m.x + (r.left or 0) + ONI_FIT_GAP
    local ay = m.y + (r.top or 0) + ONI_FIT_GAP + ONI_FIT_TITLE
    local aw = math.floor(m.width / s) - (r.left or 0) - (r.right or 0) - 2 * ONI_FIT_GAP
    local ah = math.floor(m.height / s) - (r.top or 0) - (r.bottom or 0) - 2 * ONI_FIT_GAP - ONI_FIT_TITLE
    if aw < 200 or ah < 150 then return end
    local at, sz = w.at, w.size
    local nw, nh = math.min(sz.x, aw), math.min(sz.y, ah)
    if nw == sz.x and nh == sz.y and at.x >= ax and at.y >= ay
        and at.x + nw <= ax + aw and at.y + nh <= ay + ah then return end
    if nw ~= sz.x or nh ~= sz.y then
        hl.dispatch(hl.dsp.window.resize({ x = nw, y = nh, window = w }))
    end
    hl.dispatch(hl.dsp.window.move({ x = math.floor(ax + (aw - nw) / 2), y = math.floor(ay + (ah - nh) / 2), window = w }))
end
hl.on("window.open", oni_fit_floating)
hl.on("window.update_state", function(w, changes)
    if changes and changes.float then oni_fit_floating(w) end
end)

-- Games from Steam (Proton's steam_app_<id>, and gamescope's window): always solid, the one
-- exception to DMS's window opacity, since a see-through game is never wanted
-- (2026-12-03); full screen keeps the screen awake, for games that don't ask themselves
-- (a gamepad isn't keyboard or mouse, so the idle timer would run while you play).
hl.window_rule({ name = "oni-games", match = { class = "^(steam_app_\\d+|gamescope)$" }, opaque = true, idle_inhibit = "fullscreen" })

-- Steam's Big Picture opens full screen. A game it starts opens on the same desktop, and
-- Hyprland then takes Big Picture out of full screen (on_focus_under_fullscreen); when
-- the last other window there closes (the game quits), Big Picture goes back to full
-- screen. It never takes full screen from a window that's still open (owner, 2026-12-03).
hl.window_rule({ name = "oni-steam-big-picture", match = { class = "^(steam)$", title = "^(Steam Big Picture Mode)$" }, fullscreen = true })
hl.on("window.close", function(closing)
    local ws = closing and closing.workspace
    if not ws then return end
    local bpm, others = nil, 0
    for _, w in ipairs(hl.get_workspace_windows(ws) or {}) do
        if w.address ~= closing.address then
            if w.class == "steam" and w.title == "Steam Big Picture Mode" then bpm = w
            else others = others + 1 end
        end
    end
    if bpm and others == 0 and (bpm.fullscreen or 0) == 0 then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle", window = bpm }))
    end
end)

-- The tray proxy for old X11 apps (oni-xembed-tray.service) keeps one 32 px box per icon.
-- It asks to be see-through (an X11 opacity hint), which Hyprland ignores, so the box
-- showed as a black dot in the middle of the screen. Invisible and never focused.
hl.window_rule({ name = "oni-xembed-container", match = { class = "^(xembedsniproxy)$" }, opacity = "0.0 override", no_blur = true, no_shadow = true, border_size = 0, rounding = 0, no_focus = true, no_anim = true })
-- JDownloader draws its tray menu as a plain window (not a Java popup), so it was tiled
-- across the screen, grey. App-specific, because nothing else marks it as a menu.
hl.window_rule({ name = "oni-jdownloader-tray-menu", match = { class = "^(org-jdownloader-.*)$", title = "^(JDownloader)$" }, float = true })

-- Browser web apps tile like normal windows
hl.window_rule({ match = { class = "^(chrome-.*)$" }, tile = true })

-- Rofi dialogs (quit confirm): frosted
hl.layer_rule({ match = { namespace = "rofi" }, blur = true, ignore_alpha = 0.05 })

-- Wisp and the color picker (DMS plugins) and the browser picker ask for their own
-- blur, the way DMS's popups do, and only when DMS's Background blur is on. Here:
-- no Hyprland fade on top of their own animation.
hl.layer_rule({ match = { namespace = "oni-wisp" }, no_anim = true })
hl.layer_rule({ match = { namespace = "oni-color-picker" }, no_anim = true })
