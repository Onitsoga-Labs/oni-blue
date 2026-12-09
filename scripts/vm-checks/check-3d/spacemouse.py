#!/usr/bin/env python3
"""Test VM only. A fake 3D mouse (uinput) with six axes and two buttons, like a SpaceMouse
Compact on USB. It moves every 0.3 s until it's unplugged. Run as root:
    python3 spacemouse.py VENDOR PRODUCT NAME SECONDS     (VENDOR and PRODUCT in hex)
"""
import fcntl, os, struct, sys, time

UI_SET_EVBIT, UI_SET_KEYBIT, UI_SET_RELBIT = 0x40045564, 0x40045565, 0x40045566
UI_DEV_SETUP, UI_DEV_CREATE, UI_DEV_DESTROY = 0x405C5503, 0x5501, 0x5502
EV_SYN, EV_KEY, EV_REL, BTN_0, BTN_1 = 0, 1, 2, 0x100, 0x101


def ev(fd, t, code, value):
    s = time.time()
    os.write(fd, struct.pack("llHHi", int(s), int((s % 1) * 1e6), t, code, value))


vendor, product, name, secs = int(sys.argv[1], 16), int(sys.argv[2], 16), sys.argv[3], float(sys.argv[4])
fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
fcntl.ioctl(fd, UI_SET_EVBIT, EV_KEY)
for k in (BTN_0, BTN_1):
    fcntl.ioctl(fd, UI_SET_KEYBIT, k)
fcntl.ioctl(fd, UI_SET_EVBIT, EV_REL)
for r in range(6):                       # REL_X, Y, Z, RX, RY, RZ
    fcntl.ioctl(fd, UI_SET_RELBIT, r)
fcntl.ioctl(fd, UI_DEV_SETUP, struct.pack("HHHH80sI", 0x3, vendor, product, 1, name.encode(), 0))
fcntl.ioctl(fd, UI_DEV_CREATE)
end = time.time() + secs
while time.time() < end:
    time.sleep(0.3)
    ev(fd, EV_REL, 0, 40)                # push right
    ev(fd, EV_REL, 4, -25)               # and twist
    ev(fd, EV_SYN, 0, 0)
fcntl.ioctl(fd, UI_DEV_DESTROY)
os.close(fd)
