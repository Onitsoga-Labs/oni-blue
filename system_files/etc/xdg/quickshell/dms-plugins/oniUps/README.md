# Battery backup (oniUps)

Oni Blue's own DMS plugin for a UPS (battery backup). It shows the UPS in the bar
and sends calm notes when the power goes out and comes back.

- **Off until a UPS is set up.** Plug one in and run `oni-setup-ups`, which turns the plugin on
  and starts NUT at every boot (`nut.target`)
  (or turn it on in Settings → Plugins). Oni Blue
  also offers this at login when it sees a USB UPS (`oni-ups-check.service`).
- **Bar:** a small plug icon on wall power. On battery it shows the charge and the
  time left, in the theme's warning color, and red when the battery is low.
- **Popout:** charge, wall power or battery, time left, load and power use, a
  graph of the last 24 hours (only when the charge moved), and the last power cut.
- **Notifications:** "Power is out" after 5 seconds on battery (a short flicker
  says nothing), "Battery backup is low", and "Power is back" with how long it was
  out. They replace each other, so one power cut is one notification.

## How it works

- `OniUpsDaemon.qml` runs once while the plugin is on. Every 10 seconds (3 on
  battery, 30 when no UPS answers) it runs `upsc ups@localhost` from NUT. When NUT
  doesn't answer, it reads a USB UPS from UPower instead (charge, wall power or
  battery, time left; no load or power use), so one shows with no setup. It sends
  the notifications with `notify-send` and shares what it read with the bar
  widget through a DMS plugin global variable.
- `OniUpsWidget.qml` is the bar pill and popout. Any number of bars and screens
  read the same data, so notes are never sent twice.
- Power-cut state and the charge history live in DMS plugin state
  (`~/.local/state/dms/plugins/oniUps_state.json`), so a shell
  restart in the middle of a power cut doesn't notify again.
- The plugin only shows and tells. `upsmon` (set up by `oni-setup-ups`) is what
  shuts the computer down safely when the battery runs out.

Needs: `nut-client` (`upsc`), `nut` (driver and `upsd`, turned on by
`oni-setup-ups`), and `notify-send` (libnotify).

## Settings

| Key | Default | What it does |
|---|---|---|
| `notifyPowerOut` | `true` | Note when the power goes out |
| `notifyPowerBack` | `true` | Note when it comes back |
| `notifyLow` | `true` | Warning when the UPS battery runs low |
| `lowCharge` | `30` | Low at this charge (%), or sooner if the UPS says low (`LB`) |
| `showChargeOnMains` | `false` | Show the charge in the bar on wall power too |
| `device` | `ups@localhost` | NUT name of the UPS, for one on another computer |

## Checking it

```sh
dms ipc call oniUps status     # what the plugin read last, as JSON
dms ipc call oniUps refresh    # read again now
upsc ups@localhost             # what NUT says
```

To test without a real UPS, NUT's `dummy-ups` driver plays back a status file.
Point `[ups]` in `/etc/ups/ups.conf` at `driver = dummy-ups` and
`port = /etc/ups/test.dev`, then change `ups.status` in that file between `OL` and
`OB DISCHRG` (and `battery.charge`) to watch the bar and the notes.

## Credits

Inspired by and partly adapted from
[DMS UPS Monitor](https://github.com/acmagn/DMS-UPS-Monitor) by acmagn (MIT):
reading `upsc`, the NUT status flags, the notification state and the charge
history. Its license notice is in [LICENSE](./LICENSE).
