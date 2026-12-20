#!/usr/bin/env python3
"""Test VM only. Click the mouse at a screen point through a real (uinput) pointer, so the
click reaches a window the way a person's does. An absolute pointer, like QEMU's tablet:
the point maps onto the whole screen, with no pointer acceleration in the way. Run as root:
    python3 click.py X Y W H            left click at X,Y on a W x H screen
    python3 click.py X Y W H double     double click
    python3 click.py X Y W H right      right click
    python3 click.py X Y W H drag DX DY press at X,Y, move by DX,DY, release
"""
import fcntl
import os
import struct
import sys
import time

UI_SET_EVBIT, UI_SET_KEYBIT, UI_SET_ABSBIT = 0x40045564, 0x40045565, 0x40045567
UI_DEV_CREATE, UI_DEV_DESTROY = 0x5501, 0x5502
EV_SYN, EV_KEY, EV_ABS = 0, 1, 3
BTN_LEFT, BTN_RIGHT, ABS_X, ABS_Y, MAX = 0x110, 0x111, 0, 1, 32767


def main(a):
    if len(a) < 4:
        sys.exit(__doc__)
    x, y, w, h = (float(v) for v in a[:4])
    mode = a[4] if len(a) > 4 else "click"
    fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
    fcntl.ioctl(fd, UI_SET_EVBIT, EV_KEY)
    fcntl.ioctl(fd, UI_SET_KEYBIT, BTN_LEFT)
    fcntl.ioctl(fd, UI_SET_KEYBIT, BTN_RIGHT)
    fcntl.ioctl(fd, UI_SET_EVBIT, EV_ABS)
    fcntl.ioctl(fd, UI_SET_ABSBIT, ABS_X)
    fcntl.ioctl(fd, UI_SET_ABSBIT, ABS_Y)
    absmax = [0] * 64
    absmax[ABS_X] = absmax[ABS_Y] = MAX
    # struct uinput_user_dev: name[80], input_id (4 x u16), ff_effects_max, absmax/min/fuzz/flat
    os.write(fd, struct.pack("80sHHHHi" + "i" * 256, b"oni-check-pointer", 3, 0x1, 0x2, 1, 0,
                             *absmax, *[0] * 192))
    fcntl.ioctl(fd, UI_DEV_CREATE)
    time.sleep(1.0)  # let libinput and Hyprland pick up the new pointer

    def ev(t, code, value, syn=True):
        s = time.time()
        os.write(fd, struct.pack("llHHi", int(s), int((s % 1) * 1e6), t, code, value))
        if syn:
            os.write(fd, struct.pack("llHHi", int(s), int((s % 1) * 1e6), EV_SYN, 0, 0))

    def move(px, py):
        ev(EV_ABS, ABS_X, round(px / w * MAX), syn=False)
        ev(EV_ABS, ABS_Y, round(py / h * MAX))
        time.sleep(0.15)

    def press(v):
        ev(EV_KEY, BTN_RIGHT if mode == "right" else BTN_LEFT, v)
        time.sleep(0.08)

    # The cursor may already be on this point (a window grew under it): Hyprland then sends the
    # app no motion, and the app presses where it last saw the pointer. A step off, then on.
    move(x + 2 if x + 2 < w else x - 2, y)
    move(x, y)
    if mode == "drag":
        dx, dy = float(a[5]), float(a[6])
        press(1)
        for i in range(1, 11):
            move(x + dx * i / 10, y + dy * i / 10)
        press(0)
    else:
        for _ in range(2 if mode == "double" else 1):
            press(1)
            press(0)
    time.sleep(0.4)
    fcntl.ioctl(fd, UI_DEV_DESTROY)
    os.close(fd)


if __name__ == "__main__":
    main(sys.argv[1:])
