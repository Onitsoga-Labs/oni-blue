#!/usr/bin/env python3
"""Test VM only. A GTK 4 window with a text box that saves its text to a file on every
change, so check-dictation.sh can read what Voxtype typed into a GTK app."""
import sys
import gi
gi.require_version("Gtk", "4.0")
from gi.repository import Gtk
out = sys.argv[1]
app = Gtk.Application(application_id="org.oniblue.dictfield")
def activate(a):
    w = Gtk.ApplicationWindow(application=a, title="oni-dict-field")
    w.set_default_size(1000, 320)
    tv = Gtk.TextView()
    tv.set_wrap_mode(Gtk.WrapMode.WORD)
    buf = tv.get_buffer()
    def changed(b):
        with open(out, "w") as f:
            f.write(b.get_text(b.get_start_iter(), b.get_end_iter(), False))
    buf.connect("changed", changed)
    w.set_child(tv)
    w.present()
    tv.grab_focus()
app.connect("activate", activate)
app.run([])
