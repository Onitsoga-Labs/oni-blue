# Oni Audio

One quick settings row for sound (`Super+A`): the speaker and the volume slider, in place
of DMS's volume slider and its output and input tiles.

- **Volume**: drag or click the slider. It sets the volume of the output in use.
- **Devices**: click the speaker. A panel drops down under the row with every sound
  output, then every input. Pick one to use it. Click the speaker again to close it.
- **Microphone level**: the slider above the inputs in that panel. Its icon mutes the
  microphone; moving the slider turns it back on.
- **Mute**: right-click the speaker. Right-click again to unmute.
- DMS Settings → Plugins → Oni Audio → "Click on the speaker" swaps the two clicks.

It works through DMS's own audio service, the same calls as DMS's audio tiles, and
stores nothing but that one choice. Devices you hid in DMS Settings → Audio stay hidden
here too.

How it fits in one row: DMS makes the plugin's instance inside its quick settings tile,
and the plugin puts its row in the tile's own `bodyContent` slot. No DMS file changes.
After a DMS update, check that slot and `PluginInstanceHost` still work this way
(docs/MAINTAINING.md → Sound in quick settings).

On for new accounts. Older accounts: DMS Settings → Plugins → Oni Audio, then quick
settings' Edit button → add Oni Audio.
