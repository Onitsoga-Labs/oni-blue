# Privacy controls (oniPrivacy)

Oni Blue's own DMS plugin for the microphone, camera and screen sharing. It takes the
place of DMS's privacy indicator in the bar for new accounts: the same icons, but a
click opens a popout where you can act on them.

- **Bar:** a microphone, camera and screen share icon, red while an app uses the
  microphone or camera, the warning color while the screen is shared. The microphone
  and camera icons are crossed out while they're off. Each can be hidden in its
  settings.
- **Any click opens the popout.** Nothing switches from the bar itself, so a stray
  click never mutes a call or turns the camera off (owner, 2026-12-03).
- **Microphones:** one switch mutes every microphone, and any plugged in while they're
  muted. Apps keep running and hear silence. Unmuting one in quick settings (its icon or its slider) ends it.
- **Camera:** one switch turns the camera off. Apps keep running and see a black
  picture; nothing crashes or asks again. It stays off after a restart, until you
  turn it on. It asks for no password.
- **Screen sharing:** every app sharing the screen, with **Stop**.
- Each card lists the apps using it, with **Close** for an app that holds the camera itself.

Everything starts as it was: microphones on, camera on.

## How Camera off works

Two parts, because apps reach a camera in two ways.

1. **Apps that use the camera through PipeWire** (Flatpak apps through the portal, GNOME
   apps, OBS, Firefox): `oni-camera-off.service` (a user service) runs a black picture,
   a small GStreamer source named "Camera off" in PipeWire, about 22 MB while it runs.
   A WirePlumber hook (`/usr/share/wireplumber/scripts/oni/camera-off.lua`) moves every
   camera stream to it, and new ones start on it. It takes each app's own size and
   format, so no app has to start again. Turning the camera on sends each app back to
   its camera. Screen sharing streams are left alone.
2. **Apps that open the camera device themselves** (Chrome, Chromium and Electron apps,
   Zoom): a USB camera is detached from its driver (uvcvideo), so they see no camera
   at all. A root helper does it, `/usr/libexec/oni-blue/camera`, which polkit lets the
   person at the computer run without a password, and only with `off` or `on`.

Cameras that can't be detached this way (the Intel and other built-in cameras of newer
laptops, which go through libcamera) still get the black picture through PipeWire. If
the computer has one, the popout says so. If an app holds the camera device itself while
the camera is off, the popout names it and offers to close it.

Off survives a restart: `/var/lib/oni-blue/camera-off` says it's off. At start-up
`oni-camera-off-boot.service` detaches the cameras, a udev rule detaches a camera
plugged in later, and `oni-camera-off.path` starts the black picture at login.

Order of switching: off starts the black picture first (apps move to it), then detaches
the cameras. On attaches the cameras first, waits until PipeWire sees them, then stops
the black picture, so an app never sees no camera at all.

## Files

| File | What it does |
|---|---|
| `PrivacyDaemon.qml` | Watches PipeWire, mutes the microphones, switches the camera, IPC |
| `PrivacyWidget.qml` | The bar icons and the popout |
| `PrivacySettings.qml` | Which icons show in the bar |
| `/usr/libexec/oni-blue/camera-switch` | Camera off and on, in order (runs as you) |
| `/usr/libexec/oni-blue/camera` | Detach and attach USB cameras (root, through pkexec) |
| `/usr/libexec/oni-blue/camera-black` | The black picture |
| `/usr/libexec/oni-blue/privacy-apps` | Which apps hold a camera device, and closing one |

## Settings

| Key | Default | What it does |
|---|---|---|
| `showMic` | `true` | Microphone icon in the bar |
| `showCamera` | `true` | Camera icon in the bar |
| `showScreenShare` | `true` | Screen share icon in the bar |

## Checking it

```sh
dms ipc call oni-privacy status          # everything, as JSON
dms ipc call oni-privacy mics mute       # or unmute, toggle
dms ipc call oni-privacy camera off      # or on, toggle
dms ipc call oni-privacy open            # the popout (close closes it)
dms ipc call oni-privacy streams         # apps reading video, and from where
/usr/libexec/oni-blue/camera status      # off or not, cameras detached, cameras kept
```

Tests: `scripts/test-camera-off/run.sh` (PipeWire and WirePlumber in the image, run by
`scripts/build.sh`) and `scripts/vm-checks/run.sh privacy` (the plugin in the test VM).
