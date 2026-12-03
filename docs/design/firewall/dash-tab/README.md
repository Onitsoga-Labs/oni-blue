# Firewall (oniFirewall): parked dash tab

**Not in the image.** Owner (2026-12-02): the Firewall app ships as its own window
(`system_files/usr/share/oni-blue/firewall-app`). This quick dash tab is kept here for
later, to sit next to the app. To ship it: move this folder to
`system_files/etc/xdg/quickshell/dms-plugins/oniFirewall/`, add `"oniFirewall":
{"enabled": true}` to `/etc/skel/.config/dms/plugin_settings.json`, a `test -f` in
`build_files/build.sh`, and add the folder back to `scripts/check-translations.py` if it
doesn't scan it. It worked in the test VM on 2026-12-02 (14/14 checks). Below is how it was.


Oni Blue's firewall app: a DMS dash tab, also **Firewall** in the launcher
(`com.onitsoga.OniBlue.Firewall.desktop` runs `dms ipc call dash open plugin_oniFirewall`).

- **On or off.** Shows whether Oni Blue's firewall is on (the Fedora Workstation
  policy: ports 1025-65535 open to your network, 1-1024 and SSH closed), off, or
  replaced by firewalld. Turn off, Turn on, or go back from firewalld.
- **Apps.** A switch per app people open ports for: SSH, LocalSend, KDE Connect,
  Syncthing, Minecraft, Steam and a web server. On means the network can reach it.
- **Ports.** Open or close any port or range, TCP, UDP or both. Your changes are
  listed by name where known, each with Reset (back to the default).
- **How.** It reads `/usr/libexec/oni-blue/firewall list` as you. Every change runs
  that helper through `pkexec` (polkit action `com.onitsoga.oniblue.firewall`), so
  DMS's own password prompt asks; the password is never typed into this page. The
  helper keeps your changes in `/etc/oni-blue/firewall.d/local.nft`, so they stay
  after restarts and updates. Nothing runs while the tab is closed.

In a terminal: `ujust firewall`. How the firewall works: docs/MAINTAINING.md → Firewall.
