# Test VM only. A minimal tray app the modern way (StatusNotifierItem over D-Bus, what
# Electron, Qt and Steam use): it registers with the tray watcher and stays until killed.
# python3 sni.py TITLE
import sys
from gi.repository import Gio, GLib

XML = """<node><interface name="org.kde.StatusNotifierItem">
<property name="Category" type="s" access="read"/><property name="Id" type="s" access="read"/>
<property name="Title" type="s" access="read"/><property name="Status" type="s" access="read"/>
<property name="IconName" type="s" access="read"/>
<method name="Activate"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
</interface></node>"""
title = sys.argv[1]
props = {"Category": "ApplicationStatus", "Id": title, "Title": title, "Status": "Active",
         "IconName": "dialog-information"}
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
bus.register_object("/StatusNotifierItem", Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0],
                    lambda *a: a[-1].return_value(None),
                    lambda c, s, p, i, name: GLib.Variant("s", props[name]), None)
name = f"org.kde.StatusNotifierItem-{Gio.Credentials.new().get_unix_pid()}-1"
Gio.bus_own_name_on_connection(bus, name, 0, None, None)


def register(*_):
    # Register now, and again whenever a (new) tray watcher appears, as real apps do
    bus.call("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher",
             "org.kde.StatusNotifierWatcher", "RegisterStatusNotifierItem",
             GLib.Variant("(s)", (name,)), None, 0, -1, None, None)


Gio.bus_watch_name_on_connection(bus, "org.kde.StatusNotifierWatcher", 0, register, None)
GLib.MainLoop().run()
