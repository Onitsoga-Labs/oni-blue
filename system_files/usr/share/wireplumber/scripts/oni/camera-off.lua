-- Oni Blue: Camera off (the Privacy controls in the bar, oniPrivacy).
--
-- While the "default" metadata holds the key oni.camera-off, every app's camera
-- stream is linked to the black picture "oni-camera-off" (made by the user
-- service oni-camera-off.service) instead of a real camera. The app keeps
-- running and sees black. Screen shares are left alone. When the key goes, a
-- rescan links the apps back to their camera. Without the key this does nothing.
-- If the black picture is missing, the stream gets nothing rather than the camera.
-- docs/MAINTAINING.md -> Privacy controls.

lutils = require ("linking-utils")
cutils = require ("common-utils")
log = Log.open_topic ("s-oni-camera-off")

local BLACK = "oni-camera-off"

local function camera_off ()
  local md = cutils.get_default_metadata_object ()
  return md ~= nil and md:find (0, "oni.camera-off") ~= nil
end

-- A real camera: a v4l2 or libcamera node, or a node that says it is a camera
local function is_camera (props)
  if props ["node.name"] == BLACK then
    return false
  end
  local api = props ["device.api"]
  return api == "v4l2" or api == "libcamera" or props ["media.role"] == "Camera"
end

-- WirePlumber never moves a stream that says "don't reconnect" (GStreamer apps,
-- browsers): it would keep the old link next to the new one, or destroy the
-- stream when the black picture goes. Unlink those here, so prepare-link links
-- the new target like a first link.
local function unlink_peer (si, si_props, si_flags)
  if si_flags.peer_id == nil or not cutils.parseBool (si_props ["node.dont-reconnect"]) then
    return
  end
  local link = lutils.lookupLink (si.id, si_flags.peer_id)
  if link then
    link:remove ()
  end
  si_flags.peer_id = nil
  si_flags.was_handled = nil
end

SimpleEventHook {
  name = "oni/camera-off",
  after = "linking/find-best-target",
  before = "linking/prepare-link",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "select-target" },
    },
  },
  execute = function (event)
    local source, om, si, si_props, si_flags, target =
        lutils:unwrap_select_target_event (event)

    -- only apps' video inputs (cameras and screen shares)
    if si_props ["item.node.type"] ~= "stream" or
        si_props ["item.node.direction"] ~= "input" or
        si_props ["media.type"] ~= "Video" then
      return
    end

    local black = om:lookup {
      type = "SiLinkable",
      Constraint { "node.name", "=", BLACK },
    }
    local on_black = black ~= nil and si_flags.peer_id == black.id

    if not camera_off () then
      -- Camera back on: from the black picture to the camera WirePlumber picked
      if on_black and target and target.id ~= black.id then
        log:info (si, "camera on: " .. tostring (si_props ["node.name"]) .. " goes back to its camera")
        unlink_peer (si, si_props, si_flags)
      end
      return
    end

    if target then
      local tprops = target.properties
      if tprops ["node.name"] == BLACK then
        return
      end
      -- a screen share the app asked for by name: leave it
      if not is_camera (tprops) and si_flags.has_defined_target then
        return
      end
    end

    if on_black then
      event:set_data ("target", black)
      return
    end
    log:info (si, string.format ("camera off: %s gets %s",
        tostring (si_props ["node.name"]), black and "the black picture" or "nothing"))
    unlink_peer (si, si_props, si_flags)
    si_flags.can_passthrough = false
    si_flags.has_node_defined_target = false
    event:set_data ("target", black)
  end
}:register ()

-- Relink when Camera off is switched on or off
SimpleEventHook {
  name = "oni/camera-off-changed",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "metadata-changed" },
      Constraint { "metadata.name", "=", "default" },
      Constraint { "event.subject.key", "=", "oni.camera-off" },
    },
  },
  execute = function (event)
    event:get_source ():call ("schedule-rescan", "linking")
  end
}:register ()
