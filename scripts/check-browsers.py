#!/usr/bin/env python3
"""Check the Flathub browsers in browsers.json the way Bazaar shows them.

For each browser installed from Flathub, this reads Flathub's public data and prints:
  - verified: Flathub's check that the app comes from its real developer
  - open source: Flathub's license flag
  - Bazaar's safety rating (Safe, Low Risk, Medium Risk, High Risk) and why

The rating follows Bazaar's own rules (bazaar-org/bazaar: src/bz-app-permissions.c and
src/bz-safety-calculator.c): every permission has a level, the highest one wins, and an
open-source app goes down one level. Rerun it after Flathub updates a browser.

    scripts/check-browsers.py           print the table
    scripts/check-browsers.py --write   also save "verified" and "bazaar" into browsers.json
"""
import json
import pathlib
import sys
import urllib.request

LIST = pathlib.Path(__file__).resolve().parent.parent / "system_files/usr/share/oni-blue/browsers.json"
API = "https://flathub.org/api/v2"

SAFE, LOW, MEDIUM, HIGH = 0, 1, 2, 3
LABEL = {SAFE: "Safe", LOW: "Low Risk", MEDIUM: "Medium Risk", HIGH: "High Risk"}

# Filesystem entries Bazaar knows by name (anything else is "another folder")
FS_KNOWN = {
    "home": "home", "home:rw": "home", "~": "home", "~:rw": "home",
    "home:ro": "home-read", "~:ro": "home-read",
    "host": "host", "host:rw": "host", "host:ro": "host-read",
    "xdg-config/kdeglobals:ro": None,
    "xdg-download": "downloads", "xdg-download:rw": "downloads", "xdg-download:ro": "downloads",
    "xdg-data/flatpak/overrides:create": "escape",
    "xdg-run/pipewire-0": "screen", "xdg-run/pipewire-0:rw": "screen", "xdg-run/pipewire-0:ro": "screen",
    "xdg-run/gvfsd": "host",
}
# Session-bus names Bazaar counts as a permission of their own (else: one "service" row)
BUS_KNOWN = {"ca.desrt.dconf": "settings", "org.freedesktop.Flatpak": "escape",
             "org.freedesktop.impl.portal.PermissionStore": "escape"}


def get(path):
    with urllib.request.urlopen(f"{API}/{path}", timeout=30) as r:
        return json.load(r)


def rate(app_id, perms, foss):
    """Bazaar's rating for one app: (level, reasons)."""
    why = {}

    def add(level, reason):
        why[reason] = max(level, why.get(reason, SAFE))

    sockets = set(perms.get("sockets", []))
    devices = set(perms.get("devices", []))
    network = "network" in perms.get("shared", [])
    if network:
        add(LOW, "internet")
    if "system-bus" in sockets or "session-bus" in sockets or "gpg-agent" in sockets:
        add(HIGH, "can leave its sandbox")
    if ("x11" in sockets and "fallback-x11" not in sockets) or ("fallback-x11" in sockets and "wayland" not in sockets):
        add(HIGH, "uses the older X11 display system")
    if "all" in devices:
        add(MEDIUM if network else LOW, "all devices (webcam, controllers)")
    if "shm" in devices or "kvm" in devices:
        add(MEDIUM, "system devices")
    other_fs = MEDIUM if network else LOW
    for fs in perms.get("filesystems", []):
        kind = FS_KNOWN.get(fs, "other")
        if kind in ("home", "home-read"):
            add(HIGH, "your whole home folder")
        elif kind in ("host", "host-read"):
            add(HIGH, "all your files")
        elif kind == "escape":
            add(HIGH, "can leave its sandbox")
        elif kind == "screen":
            add(MEDIUM, "screen and audio (PipeWire)")
        elif kind in ("downloads", "other"):
            add(other_fs, "some folders")
    for bus in ("session-bus", "system-bus"):
        for level in ("talk", "own"):
            for name in perms.get(bus, {}).get(level, []):
                if bus == "session-bus" and (name == app_id or name.startswith(app_id + ".")
                                             or name == "org.mpris.MediaPlayer2." + app_id
                                             or name == "org.freedesktop.DBus" or name.startswith("org.freedesktop.portal.")):
                    continue
                k = BUS_KNOWN.get(name) if bus == "session-bus" else None
                if name.startswith("org.gtk.vfs.") and bus == "session-bus":
                    add(HIGH, "all your files")
                elif k == "escape":
                    add(HIGH, "can leave its sandbox")
                else:
                    add(MEDIUM, "talks to other services")
    level = max(why.values(), default=SAFE)
    if foss and level in (MEDIUM, HIGH):
        level -= 1
    top = sorted(r for r, v in why.items() if v == max(why.values(), default=SAFE))
    if not foss:
        top.append("closed source")
    return level, top


def main():
    write = "--write" in sys.argv[1:]
    browsers = json.loads(LIST.read_text())
    print(f"{'Browser':<22}{'Verified':<10}{'Open source':<13}{'Bazaar':<13}Why")
    for b in browsers:
        if b.get("how") != "flathub":
            continue
        app = b["app"]
        perms = get(f"summary/{app}?branch=stable")["metadata"]["permissions"]
        meta = get(f"appstream/{app}")
        verified = str((meta.get("metadata") or {}).get("flathub::verification::verified", "")).lower() == "true"
        foss = bool(meta.get("is_free_license"))
        level, why = rate(app, perms, foss)
        print(f"{b['name']:<22}{'yes' if verified else 'NO':<10}{'yes' if foss else 'no':<13}{LABEL[level]:<13}{', '.join(why)}")
        b["verified"] = verified
        b["bazaar"] = LABEL[level]
        b["bazaarWhy"] = ", ".join(why)
    if write:
        LIST.write_text(json.dumps(browsers, indent=2, ensure_ascii=False) + "\n")
        print(f"Saved to {LIST}")


if __name__ == "__main__":
    main()
