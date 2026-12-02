-- Stub Hyprland Lua API: runs general.lua and records exec_cmd lines
local out = io.open(os.getenv("CMDS_OUT"), "w")
local function any() return setmetatable({}, { __index = function(t, k) return any() end, __call = function() return any() end }) end
hl = any()
hl.exec_cmd = function(c) out:write(c, "\n") end
hl.config = function() end
hl.plugin = { load = function() end, hyprbars = { add_button = function(b) out:write("BUTTON\t", b.action, "\t", b.bg_color, "\n") end } }
hl.dsp = nil
local ok, err = pcall(dofile, os.getenv("GENERAL_LUA"))
if not ok then out:write("ERROR\t", tostring(err), "\n") end
out:close()
