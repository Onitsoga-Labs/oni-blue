#!/usr/bin/env python3
"""Test VM only. A virtual mouse (uinput), so moves go through libinput in Hyprland the
way a real mouse's do (a warp doesn't move focus the same way). Run as root:
    python3 mouse.py move DX DY      move by DX, DY in small steps
"""
import fcntl, os, struct, sys, time

UI_SET_EVBIT, UI_SET_KEYBIT, UI_SET_RELBIT = 0x40045564, 0x40045565, 0x40045566
UI_DEV_SETUP, UI_DEV_CREATE, UI_DEV_DESTROY = 0x405C5503, 0x5501, 0x5502
EV_SYN, EV_KEY, EV_REL, REL_X, REL_Y, BTN_LEFT, BTN_RIGHT = 0, 1, 2, 0, 1, 0x110, 0x111


def ev(fd, t, code, value):
    s = time.time()
    os.write(fd, struct.pack("llHHi", int(s), int((s % 1) * 1e6), t, code, value))


fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
fcntl.ioctl(fd, UI_SET_EVBIT, EV_KEY)
for k in (BTN_LEFT, BTN_RIGHT):
    fcntl.ioctl(fd, UI_SET_KEYBIT, k)
fcntl.ioctl(fd, UI_SET_EVBIT, EV_REL)
for r in (REL_X, REL_Y):
    fcntl.ioctl(fd, UI_SET_RELBIT, r)
fcntl.ioctl(fd, UI_DEV_SETUP, struct.pack("HHHH80sI", 0x3, 0x1, 0x4, 1, b"oni-check-mouse", 0))
fcntl.ioctl(fd, UI_DEV_CREATE)
time.sleep(1.5)   # libinput and Hyprland add it
if sys.argv[1:2] == ["move"]:
    dx, dy, steps = int(sys.argv[2]), int(sys.argv[3]), 20
    for _ in range(steps):
        ev(fd, EV_REL, REL_X, dx // steps)
        ev(fd, EV_REL, REL_Y, dy // steps)
        ev(fd, EV_SYN, 0, 0)
        time.sleep(0.02)
time.sleep(0.3)
fcntl.ioctl(fd, UI_DEV_DESTROY)
os.close(fd)
