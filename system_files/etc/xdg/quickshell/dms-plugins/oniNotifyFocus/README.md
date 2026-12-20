# Bring apps forward (oniNotifyFocus)

Oni Blue's DMS plugin (called "Notification buttons" until 2026-12-20) so a click that
opens an app takes you to that app's window: a notification button (Open, Show, View,
Reply), or the app's tray icon while its window is already open somewhere else.

**Notification buttons.**
Clicking a button sends it to the app, which asks Hyprland to come forward. Hyprland
wants proof that you just used that app (an xdg-activation token). The notification
server should hand one over with the click, but Quickshell, which DMS is built on, doesn't. An app with
no recent input of its own, and every X11 app, then only turns urgent.

This plugin listens for the click (`ActionInvoked` on the session bus, through DMS's
D-Bus bridge). If a window of the same app turns urgent within 5 seconds, it focuses
that window. The app is matched by its window class against the notification's
`desktop-entry` and app name (`NotifyMatch.js`; `node scripts/test-notify-focus.js`).
Buttons that don't ask for a window (Mark as read) move nothing, and an unrelated app
turning urgent is left alone.

**Tray icons.** Many apps do nothing when you click their icon and their window is
already open, or only turn urgent, so a window on another workspace or screen stays
there. `/usr/libexec/oni-blue/tray-focus` sees the click (`Activate` on the session bus)
and, if that app's window still isn't in front a moment later, names it; the plugin
focuses it. The app's window is found by the process that owns the icon (or its
children), its Flatpak instance, or a class equal to the icon's name, never the terminal
that started it. An app with no window open (hidden to the tray) is left to open one.

docs/MAINTAINING.md → Notifications.
