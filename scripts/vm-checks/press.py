#!/usr/bin/env python3
"""Test VM only. Press keys through a real (uinput) keyboard, so Hyprland's binds fire.

wtype's virtual keyboard still types text into a window, but Hyprland 0.57 doesn't run
binds for it, so a check that presses Super+Space with wtype tests nothing. Run as root:
    python3 press.py super+space            one combo
    python3 press.py super esc super+period several, in order
A lone modifier (super) is a tap: press and release, like tapping the Windows key.
"""
import fcntl
import os
import struct
import sys
import time

CODES = {"esc": 1, "escape": 1, "minus": 12, "equal": 13, "backspace": 14, "tab": 15,
         "enter": 28, "return": 28, "ctrl": 29, "shift": 42, "alt": 56, "space": 57,
         "super": 125, "logo": 125, "semicolon": 39, "comma": 51, "period": 52, "dot": 52,
         "slash": 53, "left": 105, "right": 106, "up": 103, "down": 108, "home": 102,
         "end": 107, "pageup": 104, "pagedown": 109, "delete": 111,
         "bracketleft": 26, "bracketright": 27}
CODES.update(zip("1234567890", range(2, 12)))
CODES.update(zip("qwertyuiop", range(16, 26)))
CODES.update(zip("asdfghjkl", range(30, 39)))
CODES.update(zip("zxcvbnm", range(44, 51)))
CODES.update({"f%d" % i: 58 + i for i in range(1, 11)})
MODS = {"super", "logo", "ctrl", "shift", "alt"}

UI_SET_EVBIT, UI_SET_KEYBIT, UI_DEV_CREATE, UI_DEV_DESTROY = 0x40045564, 0x40045565, 0x5501, 0x5502
EV_SYN, EV_KEY = 0, 1


def combos(args):
    out = []
    for a in args:
        parts = a.lower().split("+")
        for p in parts:
            if p not in CODES:
                sys.exit("press.py: unknown key %r (known: %s)" % (p, " ".join(sorted(CODES))))
        out.append([CODES[p] for p in parts])
    return out


def main(args):
    if not args:
        sys.exit(__doc__)
    todo = combos(args)
    fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
    fcntl.ioctl(fd, UI_SET_EVBIT, EV_KEY)
    for code in set(CODES.values()):
        fcntl.ioctl(fd, UI_SET_KEYBIT, code)
    # struct uinput_user_dev: name[80], input_id (4 x u16), ff_effects_max, 4 x 64 abs ints
    os.write(fd, struct.pack("80sHHHHi" + "i" * 256, b"oni-check-keyboard", 3, 0x1, 0x1, 1, 0, *[0] * 256))
    fcntl.ioctl(fd, UI_DEV_CREATE)
    time.sleep(1.0)  # let libinput and Hyprland pick up the new keyboard

    def ev(code, value):
        t = time.time()
        sec, usec = int(t), int((t % 1) * 1e6)
        os.write(fd, struct.pack("llHHi", sec, usec, EV_KEY, code, value))
        os.write(fd, struct.pack("llHHi", sec, usec, EV_SYN, 0, 0))
        time.sleep(0.03)

    for keys in todo:
        for k in keys:
            ev(k, 1)
        for k in reversed(keys):
            ev(k, 0)
        time.sleep(0.3)
    time.sleep(0.3)
    fcntl.ioctl(fd, UI_DEV_DESTROY)
    os.close(fd)


if __name__ == "__main__":
    main(sys.argv[1:])
