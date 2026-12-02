-- Run one eval string with a stub hl.window_rule; print rules in order
local rows = {}
hl = { window_rule = function(r)
  print(table.concat({ r.name, r.match.class or "", r.match.title or "", tostring(r["hyprbars:no_bar"]) }, "\t"))
  return { set_enabled = function() end }
end, config = function() end }
local f = io.open(arg[1]); local code = f:read("a"); f:close()
local chunk, err = load(code)
if not chunk then print("LOADERR\t" .. err) os.exit(1) end
chunk()
