# Lid (oniLid)

Oni Blue's DMS plugin for what closing a laptop's lid does, per account, in
DMS Settings → Plugins → Lid: **Sleep** (the default) or **Keep running**, set apart
for on battery and plugged in.

Sleep is logind's own rule (`/usr/lib/systemd/logind.conf.d/50-oni-blue-power.conf`).
Keep running holds logind's lid lock (`systemd-inhibit --what=handle-lid-switch`) while
you're logged in, the lock DMS's own "Stay awake with the lid closed" takes. No system
file is written and no password is needed. When the lid closes while it keeps running,
the screen locks if DMS's "Lock before suspend" is on, as DMS does itself.

docs/MAINTAINING.md → Sleep and battery.
