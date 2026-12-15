# Notification buttons (oniNotifyFocus)

Oni Blue's DMS plugin so a notification button that opens its app (Open, Show, View,
Reply) brings that app to the front.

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

docs/MAINTAINING.md → Notifications.
