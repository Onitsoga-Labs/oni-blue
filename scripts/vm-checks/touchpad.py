#!/usr/bin/env python3
"""Test VM only. A virtual multitouch touchpad (uinput), so taps and swipes go through
libinput in Hyprland the way a laptop's do. Run as root:
    python3 touchpad.py tap N        N fingers tap (1 left click, 2 right click, 3 middle)
    python3 touchpad.py swipe N DIR  N fingers swipe up, down, left or right
"""
import fcntl, os, struct, sys, time

UI_SET_EVBIT, UI_SET_KEYBIT, UI_SET_ABSBIT, UI_SET_PROPBIT = 0x40045564, 0x40045565, 0x40045567, 0x4004556E
UI_DEV_SETUP, UI_ABS_SETUP, UI_DEV_CREATE, UI_DEV_DESTROY = 0x405C5503, 0x401C5504, 0x5501, 0x5502
EV_SYN, EV_KEY, EV_ABS = 0, 1, 3
BTN_LEFT, BTN_TOUCH = 0x110, 0x14A
TOOLS = {1: 0x145, 2: 0x14D, 3: 0x14E, 4: 0x14F}   # BTN_TOOL_FINGER, DOUBLETAP, TRIPLETAP, QUADTAP
ABS_X, ABS_Y, MT_SLOT, MT_X, MT_Y, MT_ID = 0x00, 0x01, 0x2F, 0x35, 0x36, 0x39
W, H, RES = 1200, 800, 12          # 100 x 66 mm
PROP_POINTER, PROP_BUTTONPAD = 0, 2


def make():
    fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
    fcntl.ioctl(fd, UI_SET_EVBIT, EV_KEY)
    for k in (BTN_LEFT, BTN_TOUCH, *TOOLS.values()):
        fcntl.ioctl(fd, UI_SET_KEYBIT, k)
    fcntl.ioctl(fd, UI_SET_EVBIT, EV_ABS)
    for code, mx in ((ABS_X, W), (ABS_Y, H), (MT_SLOT, 4), (MT_X, W), (MT_Y, H), (MT_ID, 65535)):
        fcntl.ioctl(fd, UI_SET_ABSBIT, code)
        res = RES if code in (ABS_X, ABS_Y, MT_X, MT_Y) else 0
        # struct uinput_abs_setup: u16 code, (pad), input_absinfo {value, min, max, fuzz, flat, resolution}
        fcntl.ioctl(fd, UI_ABS_SETUP, struct.pack("HxxIiiiii", code, 0, 0, mx, 0, 0, res))
    fcntl.ioctl(fd, UI_SET_PROPBIT, PROP_POINTER)
    fcntl.ioctl(fd, UI_SET_PROPBIT, PROP_BUTTONPAD)
    # struct uinput_setup: input_id (bustype, vendor, product, version), name[80], ff_effects_max
    fcntl.ioctl(fd, UI_DEV_SETUP, struct.pack("HHHH80sI", 0x18, 0x1, 0x3, 1, b"oni-check-touchpad", 0))
    fcntl.ioctl(fd, UI_DEV_CREATE)
    time.sleep(2.0)   # udev tags it a touchpad, libinput and Hyprland add it
    return fd


def ev(fd, t, code, value):
    s = time.time()
    os.write(fd, struct.pack("llHHi", int(s), int((s % 1) * 1e6), t, code, value))


def frame(fd, pts, n_prev):
    """pts: list of (x, y) for the fingers down now; [] lifts them all."""
    for i in range(max(len(pts), n_prev)):
        ev(fd, EV_ABS, MT_SLOT, i)
        if i < len(pts):
            if i >= n_prev:
                ev(fd, EV_ABS, MT_ID, 100 + i)
            ev(fd, EV_ABS, MT_X, int(pts[i][0]))
            ev(fd, EV_ABS, MT_Y, int(pts[i][1]))
        else:
            ev(fd, EV_ABS, MT_ID, -1)
    if pts:
        ev(fd, EV_ABS, ABS_X, int(pts[0][0]))
        ev(fd, EV_ABS, ABS_Y, int(pts[0][1]))
    if len(pts) != n_prev:
        ev(fd, EV_KEY, BTN_TOUCH, 1 if pts else 0)
        if n_prev:
            ev(fd, EV_KEY, TOOLS[n_prev], 0)
        if pts:
            ev(fd, EV_KEY, TOOLS[len(pts)], 1)
    ev(fd, EV_SYN, 0, 0)


def fingers(n, cx, cy):
    return [(cx + (i - (n - 1) / 2) * 180, cy) for i in range(n)]


def main(a):
    if len(a) < 2 or a[0] not in ("tap", "swipe"):
        sys.exit(__doc__)
    n = int(a[1])
    fd = make()
    try:
        if a[0] == "tap":
            frame(fd, fingers(n, W / 2, H / 2), 0)
            time.sleep(0.06)
            frame(fd, [], n)
        else:
            dx, dy = {"up": (0, -1), "down": (0, 1), "left": (-1, 0), "right": (1, 0)}[a[2]]
            sx, sy = W / 2 - dx * 300, H / 2 - dy * 250
            frame(fd, fingers(n, sx, sy), 0)
            for i in range(1, 21):
                time.sleep(0.015)
                frame(fd, fingers(n, sx + dx * 30 * i, sy + dy * 25 * i), n)
            time.sleep(0.05)
            frame(fd, [], n)
        time.sleep(0.8)   # libinput's tap timeout, then the event reaches the window
    finally:
        fcntl.ioctl(fd, UI_DEV_DESTROY)
        os.close(fd)


if __name__ == "__main__":
    main(sys.argv[1:])
