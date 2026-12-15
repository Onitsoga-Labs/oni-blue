# Lid (oniLid)

Oni Blue's DMS plugin for what closing a laptop's lid does, per account, in
DMS Settings → Plugins → Lid: **Sleep** (the default) or **Keep running**, set apart
for on battery and plugged in.

Sleep is logind's own rule (`/usr/lib/systemd/logind.conf.d/50-oni-blue-power.conf`).
Keep running holds logind's lid lock (`systemd-inhibit --what=handle-lid-switch`) while
you're logged in, the lock DMS's own "Stay awake with the lid closed" takes. No system
file is written and no password is needed. When the lid closes while it keeps running,
the screen locks if DMS's "Lock before suspend" is on, as DMS does itself.

Whenever the computer keeps running with the lid closed (Keep running, another screen,
or DMS's Keep awake), the laptop's screen goes dark, or with another screen it's taken
away so your windows move over. Opening the lid brings it back. `LidPlan.js` decides;
`node scripts/test-lid.js` checks every case.

Switch the plugin off and everything goes back: the lid lock is let go and the screen
comes back as your monitor settings say.

docs/MAINTAINING.md → Sleep and battery.
