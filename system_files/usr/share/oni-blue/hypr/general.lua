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
local _hb_buttons_user = (os.getenv("XDG_CONFIG_HOME") or ((os.getenv("HOME") or "") .. "/.config")) .. "/hypr/hyprbars-buttons.txt"
local _hb_btn_actions = {
    close = "hyprctl eval 'hl.dispatch(hl.dsp.window.close())'",
    maximize = "hyprctl eval 'hl.dispatch(hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"toggle\" }))'",
    fullscreen = "hyprctl eval 'hl.dispatch(hl.dsp.window.fullscreen({ mode = \"fullscreen\", action = \"toggle\" }))'",
    float = "hyprctl eval 'hl.dispatch(hl.dsp.window.float())'"
}
if hl.plugin.hyprbars ~= nil and hl.plugin.hyprbars.add_button ~= nil then
    local f = io.open(_hb_buttons_user, "r")
    if f then
        for line in f:lines() do
            local icon, action = line:match("^([^#\t][^\t]*)\t([%a]+)%s*$")
            if icon and _hb_btn_actions[action] then
                hl.plugin.hyprbars.add_button({ bg_color = "rgb(55,55,55)", fg_color = "rgb(240,240,240)", size = 18, icon = icon, action = _hb_btn_actions[action] })
            end
        end
        f:close()
    else
        hl.plugin.hyprbars.add_button({ bg_color = "rgb(55,55,55)", fg_color = "rgb(240,240,240)", size = 18, icon = "x", action = _hb_btn_actions.close })
        hl.plugin.hyprbars.add_button({ bg_color = "rgb(55,55,55)", fg_color = "rgb(240,240,240)", size = 18, icon = "O", action = _hb_btn_actions.maximize })
    end
end

-- Smart title bars: ON for apps without their own header (terminals, small tools),
-- OFF for apps that draw their own (browsers, IDEs, GNOME apps, Electron, Steam...).
-- Per-app overrides: DMS → Title bars (or `hyprbars-toggle`). Reopen windows to see changes.
local function no_bar(name, class_re)
    hl.exec_cmd("hyprctl eval 'hl.window_rule({ name = \"" .. name .. "\", match = { class = \"" .. class_re .. "\" }, [\"hyprbars:no_bar\"] = true })'")
end
no_bar("no-hyprbars-browsers", [[^(helium|Helium|thorium-.*|Google-chrome|google-chrome|chromium|chromium-browser|firefox|org\\.mozilla\\.firefox|librewolf|brave-browser|com\\.brave\\.Browser|microsoft-edge|chrome-.*|.*-Default|zen)$]])
no_bar("no-hyprbars-ides", [[^(cursor|Cursor|code|code-oss|Code|antigravity|Antigravity|kiro|Kiro|jetbrains-.*|dev\\.zed\\.Zed|org\\.kde\\.kate|org\\.kde\\.kwrite)$]])
no_bar("no-hyprbars-files", [[^(org\\.gnome\\.Nautilus|thunar|Thunar|dev\\.duxlabs\\.files|dux-files)$]])
no_bar("no-hyprbars-libadwaita", [[^(io\\.missioncenter\\.MissionCenter|org\\.gnome\\..*|ca\\.desrt\\.dconf-editor|io\\.github\\.kolunmi\\.Bazaar|io\\.github\\.flattool\\.Warehouse|com\\.github\\.tchx84\\.Flatseal|it\\.mijorus\\.gearlever|io\\.gitlab\\.adhami3310\\.Impression|dev\\.deedles\\.Trayscale)$]])
no_bar("no-hyprbars-electron", [[^(obsidian|md\\.Obsidian|com\\.anthropic\\.Claude|Claude|signal|Signal|org\\.signal\\.Signal|discord|vesktop|slack|Slack)$]])
no_bar("no-hyprbars-heavy", [[^(com\\.obsproject\\.Studio|obs|steam|steam_app_.*|virt-manager|org\\.wireshark\\.Wireshark|org\\.openlogi\\.openlogi)$]])
no_bar("no-hyprbars-tools", [[^(io\\.github\\.celluloid_player\\.Celluloid|qdirstat|nm-connection-editor|blueman-manager|blueman-adapters|firewall-config|org\\.kde\\..*)$]])
no_bar("no-hyprbars-dms", [[^(dev\\.duxlabs\\.shell|com\\.danklinux\\.dms)$]])

-- Per-app overrides saved by hyprbars-toggle (~/.config/hypr/hyprbars-user.txt).
-- Applied after the lists above, so one app can force its bar back on.
-- Format: class<TAB>bar   or   class<TAB>nobar
local _hb_user = (os.getenv("XDG_CONFIG_HOME") or ((os.getenv("HOME") or "") .. "/.config")) .. "/hypr/hyprbars-user.txt"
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
hl.exec_cmd([[hyprctl eval 'local en = true; local sf = io.open((os.getenv("HOME") or "") .. "/.config/hypr/hyprbars-style.txt"); if sf then local tx = sf:read("*a") or ""; sf:close(); if tx:find("enabled=0", 1, true) then en = false end end; hl.config({ plugin = { hyprbars = { enabled = en, bar_height = 31, bar_color = "rgb(28,28,28)", bar_blur = false, bar_text_font = "Inter", bar_text_size = 14, bar_text_align = "left", bar_title_enabled = true, bar_buttons_alignment = "right", bar_precedence_over_border = false, bar_part_of_window = true, bar_padding = 16, bar_button_padding = 14, icon_on_hover = false, inactive_button_color = "rgb(28,28,28)", ["col.text"] = "rgb(232,232,232)" } } })']])
hl.exec_cmd([[hyprctl eval 'hl.config({ plugin = { hyprbars = { bar_height = 30 } } })']])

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

-- ── Animations: smooth slide in/out ──
hl.curve("slideSmooth", { type = "bezier", points = {{0.25, 1.0}, {0.5, 1.0}} })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4, bezier = "slideSmooth", style = "slide bottom" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "slideSmooth", style = "slide top" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 3, bezier = "slideSmooth", style = "slide" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 3, bezier = "slideSmooth" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 2, bezier = "slideSmooth" })
